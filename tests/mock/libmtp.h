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
typedef struct {int dummy;} LIBMTP_raw_device_t;
typedef struct S {uint32_t id;char *StorageDescription;uint64_t MaxCapacity,FreeSpaceInBytes;struct S *next;} LIBMTP_devicestorage_t;
typedef struct {LIBMTP_devicestorage_t *storage;} LIBMTP_mtpdevice_t;
typedef struct F {uint32_t item_id,storage_id,parent_id;char *filename;uint64_t filesize;int filetype;struct F *next;} LIBMTP_file_t;
typedef int (*CB)(uint64_t,uint64_t,const void*);
static int mock_error=0;
static inline void LIBMTP_Init(void){}
static inline int LIBMTP_Detect_Raw_Devices(LIBMTP_raw_device_t **r,int *n){*r=calloc(1,sizeof(**r));*n=1;return 0;}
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
static inline LIBMTP_file_t *LIBMTP_Get_Filemetadata(LIBMTP_mtpdevice_t *d,uint32_t id){(void)d;LIBMTP_file_t *f=LIBMTP_new_file_t();f->item_id=id;f->storage_id=65537;f->filename=strdup("hello.txt");f->filesize=5;return f;}
static inline LIBMTP_file_t *LIBMTP_Get_Files_And_Folders(LIBMTP_mtpdevice_t *d,uint32_t sid,uint32_t parent){if(sid!=65537||parent==999){mock_error=1;return NULL;}LIBMTP_file_t *f=LIBMTP_Get_Filemetadata(d,3);if(parent==UINT32_MAX){free(f->filename);f->filename=strdup("Download");f->filetype=1;}else{f->item_id=4;}return f;}
static inline int LIBMTP_Get_File_To_File(LIBMTP_mtpdevice_t *d,uint32_t id,const char *path,CB cb,const void *ctx){(void)d;(void)id;FILE *f=fopen(path,"wb");if(!f)return 1;fwrite("hello",1,5,f);fclose(f);cb(5,5,ctx);return 0;}
static inline int LIBMTP_Send_File_From_File(LIBMTP_mtpdevice_t *d,const char *path,LIBMTP_file_t *f,CB cb,const void *ctx){(void)d;(void)path;cb(f->filesize,f->filesize,ctx);return 0;}
#endif
