#include <libmtp.h>
#include <libusb.h>
#include <time.h>
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
#include <unistd.h>
#include <sys/stat.h>
#include <inttypes.h>
#include <signal.h>
static FILE *out;
static int usb_speed = 0;
static void deadline(int sig) {
  (void)sig;
  static const char msg[] = "\nMTP operation timed out. See the last stage above; unlock phone, select File Transfer, and close competing MTP apps. Reconnect USB before retrying.\n";
  (void)write(STDERR_FILENO, msg, sizeof(msg)-1);
  _exit(124);
}
static void stage(const char *msg) { fprintf(stderr, "[MTP] %s\n", msg); fflush(stderr); }

static void str(const char *s) {
  fputc('"', out);
  if (s) {
    for (const unsigned char *p = (const unsigned char *)s; *p; p++) {
      if (*p == '"' || *p == '\\') fprintf(out, "\\%c", *p);
      else if (*p < 32) fprintf(out, "\\u%04x", *p);
      else fputc(*p, out);
    }
  }
  fputc('"', out);
}
static uint32_t num(const char *s){ return (uint32_t)strtoul(s,NULL,10); }
static int fail(LIBMTP_mtpdevice_t *d,const char *msg){fprintf(stderr,"\n%s\n",msg);if(d){LIBMTP_Dump_Errorstack(d);}return 1;}
typedef struct { struct timespec last; int emitted; } progress_context;
static int progress(uint64_t sent,uint64_t total,const void *data){
  alarm(120); // Preserve the inactivity watchdog.
  progress_context *ctx=(progress_context *)data;
  struct timespec now; if(clock_gettime(CLOCK_MONOTONIC,&now)!=0)return 0;
  double elapsed=(double)(now.tv_sec-ctx->last.tv_sec)+(double)(now.tv_nsec-ctx->last.tv_nsec)/1e9;
  // Bound IPC traffic; use the existing JSON reply channel, not stderr.
  if(!ctx->emitted || elapsed>=0.25 || (total>0 && sent>=total)){
    ctx->last=now;ctx->emitted=1;
    fprintf(out,"{\"progress\":true,\"sent\":%" PRIu64 ",\"total\":%" PRIu64 "}\n",sent,total);
    fflush(out);
  }
  return 0;
}
// Match the exact raw MTP device; never open or claim another USB interface.
static int negotiated_speed(const LIBMTP_raw_device_t *raw){
  libusb_context *context=NULL;
  if(libusb_init(&context)!=0)return 0;
  libusb_device **devices=NULL;
  ssize_t count=libusb_get_device_list(context,&devices);
  int speed=0, matches=0;
  for(ssize_t i=0;i<count;i++){
    libusb_device *dev=devices[i];
    if(libusb_get_bus_number(dev)!=raw->bus_location || libusb_get_device_address(dev)!=raw->devnum)continue;
    struct libusb_device_descriptor desc;
    if(libusb_get_device_descriptor(dev,&desc)!=0 || desc.idVendor!=raw->device_entry.vendor_id || desc.idProduct!=raw->device_entry.product_id)continue;
    speed=libusb_get_device_speed(dev);matches++;
  }
  if(count>=0)libusb_free_device_list(devices,1);
  libusb_exit(context);
  return matches==1?speed:0;
}
static LIBMTP_mtpdevice_t *open_device(void){
  stage("Detecting USB MTP devices");
  LIBMTP_raw_device_t *raw=NULL; int count=0;
  LIBMTP_error_number_t detected=LIBMTP_Detect_Raw_Devices(&raw,&count);
  fprintf(stderr,"[MTP] Discovery result=%d, devices=%d\n",(int)detected,count);
  if(detected!=LIBMTP_ERROR_NONE || !raw || count!=1){free(raw); fail(NULL,"Connect exactly one accessible MTP device. Unlock phone and select File Transfer.");return NULL;}
  usb_speed=negotiated_speed(&raw[0]);
  stage("Opening persistent MTP session (uncached)");
  LIBMTP_mtpdevice_t *d=LIBMTP_Open_Raw_Device_Uncached(&raw[0]);free(raw);
  if(!d){fail(NULL,"MTP session could not open. Close competing apps and reconnect USB.");return NULL;}
  stage("MTP session open");return d;
 }
static int execute(LIBMTP_mtpdevice_t *d,int argc,char **argv){
  if(argc<2)return 2;
  const char *cmd=argv[1]; int rc=0; progress_context ctx={0};
  LIBMTP_Clear_Errorstack(d);
  if(!strcmp(cmd,"info")){
    stage("Reading storage information");
    if(LIBMTP_Get_Storage(d,LIBMTP_STORAGE_SORTBY_NOTSORTED)<0)return fail(d,"Cannot access storage");
    char *name=LIBMTP_Get_Friendlyname(d);if(!name||!*name){free(name);name=LIBMTP_Get_Modelname(d);}
    fprintf(out,"{\"name\":");str(name&&*name?name:"Android");free(name);fprintf(out,",\"usbSpeed\":%d,\"stores\":[",usb_speed);int first=1;
    for(LIBMTP_devicestorage_t *s=d->storage;s;s=s->next){if(!first)fputc(',',out);first=0;fprintf(out,"{\"id\":%u,\"name\":",s->id);str(s->StorageDescription?s->StorageDescription:"Storage");fprintf(out,",\"capacity\":%" PRIu64 ",\"free\":%" PRIu64 "}",(uint64_t)s->MaxCapacity,(uint64_t)s->FreeSpaceInBytes);}
    fprintf(out,"]}\n");
  }else if(!strcmp(cmd,"list")&&argc==4){
    stage("Listing requested folder");
    LIBMTP_Clear_Errorstack(d);LIBMTP_file_t *f=LIBMTP_Get_Files_And_Folders(d,num(argv[2]),num(argv[3]));
    if(LIBMTP_Get_Errorstack(d)){while(f){LIBMTP_file_t *next=f->next;LIBMTP_destroy_file_t(f);f=next;}return fail(d,"Cannot list folder");}
    fprintf(out,"[");int first=1;while(f){LIBMTP_file_t *next=f->next;if(!first)fputc(',',out);first=0;fprintf(out,"{\"id\":%u,\"name\":",f->item_id);str(f->filename);fprintf(out,",\"size\":%" PRIu64 ",\"folder\":%s}",(uint64_t)f->filesize,f->filetype==LIBMTP_FILETYPE_FOLDER?"true":"false");LIBMTP_destroy_file_t(f);f=next;}fprintf(out,"]\n");
  }else if(!strcmp(cmd,"get")&&argc==6){
    stage("Checking download metadata");
    LIBMTP_file_t *f=LIBMTP_Get_Filemetadata(d,num(argv[2]));
    if(!f||LIBMTP_Get_Errorstack(d)||!f->filename||strcmp(f->filename,argv[3])||f->storage_id!=num(argv[4])||f->filetype==LIBMTP_FILETYPE_FOLDER){if(f)LIBMTP_destroy_file_t(f);return fail(d,"File changed; refresh first");}LIBMTP_destroy_file_t(f);
    stage("Downloading file"); alarm(120);
    rc=LIBMTP_Get_File_To_File(d,num(argv[2]),argv[5],progress,&ctx);
  }else if(!strcmp(cmd,"delete")&&argc==7){
    // Validate against the current directory; never delete folders or stale IDs.
    uint32_t id=num(argv[2]), storage=num(argv[4]), parent=num(argv[5]);
    uint64_t size=strtoull(argv[6],NULL,10);
    stage("Checking selected file before deletion");
    LIBMTP_file_t *f=LIBMTP_Get_Files_And_Folders(d,storage,parent);
    int matched=0;
    while(f){LIBMTP_file_t *next=f->next;if(f->item_id==id && f->filename && !strcmp(f->filename,argv[3]) && f->filesize==size && f->filetype!=LIBMTP_FILETYPE_FOLDER)matched=1;LIBMTP_destroy_file_t(f);f=next;}
    if(LIBMTP_Get_Errorstack(d)||!matched)return fail(d,"File changed or is not a regular file; refresh first");
    stage("Deleting selected file"); rc=LIBMTP_Delete_Object(d,id);
  }else if(!strcmp(cmd,"put")&&argc==6){
    struct stat st;if(stat(argv[4],&st)||!S_ISREG(st.st_mode))return fail(d,"Not a regular file");
    uint32_t storage=num(argv[2]),parent=num(argv[3]);
    stage("Checking upload destination");
    LIBMTP_Clear_Errorstack(d);LIBMTP_file_t *existing=LIBMTP_Get_Files_And_Folders(d,storage,parent);
    if(LIBMTP_Get_Errorstack(d)){while(existing){LIBMTP_file_t *next=existing->next;LIBMTP_destroy_file_t(existing);existing=next;}return fail(d,"Cannot inspect destination");}
    int collision=0;while(existing){LIBMTP_file_t *next=existing->next;if(existing->filename&&!strcmp(existing->filename,argv[5]))collision=1;LIBMTP_destroy_file_t(existing);existing=next;}if(collision)return fail(d,"File with this name already exists");
    LIBMTP_file_t *f=LIBMTP_new_file_t();if(!f)return fail(d,"Out of memory");
    f->storage_id=storage;f->parent_id=parent;f->filename=strdup(argv[5]);if(!f->filename){LIBMTP_destroy_file_t(f);return fail(d,"Out of memory");}f->filesize=(uint64_t)st.st_size;f->filetype=LIBMTP_FILETYPE_UNKNOWN;
    stage("Uploading file"); alarm(120);
    rc=LIBMTP_Send_File_From_File(d,argv[4],f,progress,&ctx);LIBMTP_destroy_file_t(f);
  }else return fail(d,"Invalid helper command");
  if(rc!=0)return fail(d,"MTP operation failed");
  if(!strcmp(cmd,"get")||!strcmp(cmd,"put")||!strcmp(cmd,"delete"))fprintf(out,"{}\n");
  return fflush(out)==0?0:1;

}
/* Each request is a line of tab-separated hex UTF-8 arguments. This avoids
   shell interpretation and permits tabs/newlines in local paths. Responses
   are one JSON line; stderr is separate. A failed request ends the session. */
static int nibble(unsigned char ch){if(ch>='0'&&ch<='9')return ch-'0';if(ch>='a'&&ch<='f')return ch-'a'+10;return -1;}
static int unhex(char *s){size_t n=strlen(s);if(n%2)return -1;for(size_t i=0;i<n;i+=2){int a=nibble(s[i]),b=nibble(s[i+1]);if(a<0||b<0||(a==0&&b==0))return -1;s[i/2]=(char)((a<<4)|b);}s[n/2]=0;return 0;}
int main(int argc,char **argv){
  if(argc<2)return 2;
  out=fdopen(dup(STDOUT_FILENO),"w");if(!out)return 2;
  if(dup2(STDERR_FILENO,STDOUT_FILENO)<0)return 2;
  struct sigaction action;memset(&action,0,sizeof(action));action.sa_handler=deadline;sigemptyset(&action.sa_mask);
  if(sigaction(SIGALRM,&action,NULL)<0)return fail(NULL,"Cannot install MTP timeout");
  LIBMTP_Init();alarm(90);
  if(!strcmp(argv[1],"detect")){
    LIBMTP_raw_device_t *raw=NULL;int count=0;LIBMTP_error_number_t result=LIBMTP_Detect_Raw_Devices(&raw,&count);free(raw);
    fprintf(stderr,"[MTP] Discovery result=%d, devices=%d\n",(int)result,count);
    if(result!=LIBMTP_ERROR_NONE||count<1)return 1;
    fprintf(out,"{\"devices\":%d}\n",count);fclose(out);return 0;
  }
  LIBMTP_mtpdevice_t *d=open_device();if(!d)return 1;
  int rc=0;
  if(!strcmp(argv[1],"serve")){
    alarm(0); char *line=NULL;size_t cap=0;ssize_t len;
    while((len=getline(&line,&cap,stdin))>=0){
      if(len<1||len>131072||line[len-1]!='\n'){rc=2;break;}
      line[len-1]=0;char *rest=line,*token;char *args[7]={argv[0]};int count=1;
      while((token=strsep(&rest,"\t"))!=NULL){if(count>=7||unhex(token)){rc=2;break;}args[count++]=token;}
      if(rc||count<2){rc=2;break;}
      alarm(90);rc=execute(d,count,args);alarm(0);if(rc)break;
    }
    free(line);
  }else{alarm(90);rc=execute(d,argc,argv);}
  stage("Closing MTP session");alarm(15);LIBMTP_Release_Device(d);fclose(out);return rc;
}
