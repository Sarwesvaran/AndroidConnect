#ifndef MOCK_USB_H
#define MOCK_USB_H
#include <stdint.h>
#include <stdlib.h>
#include <sys/types.h>
typedef struct {int unused;} libusb_context;
typedef struct {uint8_t bus, address; uint16_t vendor, product; int speed;} libusb_device;
struct libusb_device_descriptor {uint16_t idVendor, idProduct;};
static libusb_context mock_context;
static libusb_device mock_devices[]={{1,2,0x18d1,0x4ee1,4},{1,5,0x18d1,0x4ee1,3},{2,5,0x18d1,0x4ee1,4}};
static inline int libusb_init(libusb_context **c){*c=&mock_context;return 0;}
static inline void libusb_exit(libusb_context *c){(void)c;}
static inline ssize_t libusb_get_device_list(libusb_context *c,libusb_device ***list){
  (void)c; *list=calloc(4,sizeof(**list));
  for(int i=0;i<3;i++)(*list)[i]=&mock_devices[i];
  const char *speed=getenv("MOCK_USB_SPEED");if(speed)mock_devices[1].speed=atoi(speed);
  if(getenv("MOCK_USB_MISMATCH"))mock_devices[1].product=0x9999;
  return 3;
}
static inline void libusb_free_device_list(libusb_device **d,int unref){(void)unref;free(d);}
static inline uint8_t libusb_get_bus_number(libusb_device *d){return d->bus;}
static inline uint8_t libusb_get_device_address(libusb_device *d){return d->address;}
static inline int libusb_get_device_descriptor(libusb_device *d,struct libusb_device_descriptor *out){out->idVendor=d->vendor;out->idProduct=d->product;return 0;}
static inline int libusb_get_device_speed(libusb_device *d){return d->speed;}
#endif
