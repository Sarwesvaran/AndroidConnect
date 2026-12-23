#ifndef MOCK_MTP_H
#define MOCK_MTP_H
#include <stdint.h>
#include <stdlib.h>
#include <stdio.h>
#include <string.h>
typedef int LIBMTP_error_number_t;
#define LIBMTP_ERROR_NONE 0
#define LIBMTP_STORAGE_SORTBY_NOTSORTED 0
#define LIBMTP_FILETYPE_FOLDER 1
#define LIBMTP_FILETYPE_UNKNOWN 0
typedef struct {struct {uint16_t vendor_id,product_id;} device_entry;uint32_t bus_location;uint8_t devnum;} LIBMTP_raw_device_t;
typedef struct S {uint32_t id;char *StorageDescription;uint64_t MaxCapacity,FreeSpaceInBytes;struct S *next;} LIBMTP_devicestorage_t;
typedef struct {LIBMTP_devicestorage_t *storage;} LIBMTP_mtpdevice_t;
typedef struct F {uint32_t item_id,storage_id,parent_id;char *filename;uint64_t filesize;int filetype;struct F *next;} LIBMTP_file_t;
typedef int (*CB)(uint64_t,uint64_t,const void*);
static int mock_error=0;
static inline void LIBMTP_Init(void){}
static inline int LIBMTP_Detect_Raw_Devices(LIBMTP_raw_device_t **r,int *n){*r=calloc(1,sizeof(**r));(*r)->bus_location=1;(*r)->devnum=5;(*r)->device_entry.vendor_id=0x18d1;(*r)->device_entry.product_id=0x4ee1;*n=1;return 0;}
static inline LIBMTP_mtpdevice_t *LIBMTP_Open_Raw_Device_Uncached(LIBMTP_raw_device_t *r){(void)r;LIBMTP_mtpdevice_t *d=calloc(1,sizeof(*d));d->storage=calloc(1,sizeof(*d->storage));d->storage->id=65537;d->storage->StorageDescription="Internal";d->storage->MaxCapacity=100000;d->storage->FreeSpaceInBytes=90000;return d;}
static inline void LIBMTP_Release_Device(LIBMTP_mtpdevice_t *d){free(d->storage);free(d);}
static inline void LIBMTP_Dump_Errorstack(LIBMTP_mtpdevice_t *d){(void)d;fprintf(stderr,"mock error\n");}
static inline void LIBMTP_Clear_Errorstack(LIBMTP_mtpdevice_t *d){(void)d;mock_error=0;}
static inline void *LIBMTP_Get_Errorstack(LIBMTP_mtpdevice_t *d){(void)d;return mock_error?&mock_error:NULL;}
static inline int LIBMTP_Get_Storage(LIBMTP_mtpdevice_t *d,int sort){(void)d;(void)sort;return 0;}
static inline char *LIBMTP_Get_Friendlyname(LIBMTP_mtpdevice_t *d){(void)d;return strdup("Mock Android");}
static inline char *LIBMTP_Get_Modelname(LIBMTP_mtpdevice_t *d){return LIBMTP_Get_Friendlyname(d);}
static inline LIBMTP_file_t *LIBMTP_new_file_t(void){return calloc(1,sizeof(LIBMTP_file_t));}
static inline void LIBMTP_destroy_file_t(LIBMTP_file_t *f){free(f->filename);free(f);}
// Stateful mock, with a source file and uploaded entries in arbitrary folders.
static int source_deleted=0;
static struct {uint32_t id,parent;char name[512];unsigned char bytes[1024];size_t size;int deleted;} uploads[16];
static int upload_count=0;
static inline LIBMTP_file_t *mock_file(uint32_t id,uint32_t parent,const char *name,uint64_t size,int type){LIBMTP_file_t *f=LIBMTP_new_file_t();f->item_id=id;f->parent_id=parent;f->storage_id=65537;f->filename=strdup(name);f->filesize=size;f->filetype=type;return f;}
static inline LIBMTP_file_t *LIBMTP_Get_Filemetadata(LIBMTP_mtpdevice_t *d,uint32_t id){(void)d;if(id==4&&!source_deleted)return mock_file(4,3,"hello.txt",5,0);for(int i=0;i<upload_count;i++)if(uploads[i].id==id&&!uploads[i].deleted)return mock_file(id,uploads[i].parent,uploads[i].name,uploads[i].size,0);mock_error=1;return NULL;}
static inline LIBMTP_file_t *LIBMTP_Get_Files_And_Folders(LIBMTP_mtpdevice_t *d,uint32_t sid,uint32_t parent){(void)d;if(sid!=65537||parent==999){mock_error=1;return NULL;}LIBMTP_file_t *head=NULL,**tail=&head;if(parent==UINT32_MAX){head=mock_file(3,parent,"Download",0,1);head->next=mock_file(5,parent,"Documents",0,1);return head;}if(parent==3&&!source_deleted){*tail=mock_file(4,3,"hello.txt",5,0);tail=&(*tail)->next;}for(int i=0;i<upload_count;i++)if(uploads[i].parent==parent&&!uploads[i].deleted){*tail=mock_file(uploads[i].id,parent,uploads[i].name,uploads[i].size,0);tail=&(*tail)->next;}return head;}
static inline int LIBMTP_Get_File_To_File(LIBMTP_mtpdevice_t *d,uint32_t id,const char *path,CB cb,const void *ctx){(void)d;const unsigned char *bytes=NULL;size_t size=0;if(id==4&&!source_deleted){bytes=(const unsigned char *)"hello";size=5;}for(int i=0;i<upload_count;i++)if(uploads[i].id==id&&!uploads[i].deleted){bytes=uploads[i].bytes;size=uploads[i].size;}if(!bytes)return 1;FILE *f=fopen(path,"wb");if(!f)return 1;fwrite(bytes,1,size,f);fclose(f);cb(size/2,size,ctx);cb(size,size,ctx);return 0;}
static inline int LIBMTP_Send_File_From_File(LIBMTP_mtpdevice_t *d,const char *path,LIBMTP_file_t *f,CB cb,const void *ctx){(void)d;if(upload_count>=16||f->filesize>1024)return 1;FILE *input=fopen(path,"rb");if(!input)return 1;int i=upload_count;uploads[i].size=fread(uploads[i].bytes,1,1024,input);fclose(input);if(uploads[i].size!=f->filesize)return 1;uploads[i].id=100+i;uploads[i].parent=f->parent_id;snprintf(uploads[i].name,sizeof(uploads[i].name),"%s",f->filename);if(f->parent_id==6&&uploads[i].size)uploads[i].bytes[0]^=1;upload_count++;cb(f->filesize/2,f->filesize,ctx);cb(f->filesize,f->filesize,ctx);return 0;}
static inline int LIBMTP_Delete_Object(LIBMTP_mtpdevice_t *d,uint32_t id){(void)d;if(id==4&&!source_deleted){source_deleted=1;return 0;}for(int i=0;i<upload_count;i++)if(uploads[i].id==id&&!uploads[i].deleted){uploads[i].deleted=1;return 0;}return 1;}
#endif
