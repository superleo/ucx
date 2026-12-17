#
# Copyright (C) MThreads 2026. ALL RIGHTS RESERVED.
# See file LICENSE for terms.
#

AC_DEFUN([UCX_CHECK_MUSA],[
    AS_IF([test "x$musa_checked" != "xyes"], [
        AC_ARG_WITH([musa],
                    [AS_HELP_STRING([--with-musa=(DIR)],
                                    [Enable MUSA support (default is guess).])],
                    [],
                    [with_musa=guess])

        musa_happy=no
        AS_IF([test "x$with_musa" != "xno"], [
            AS_CASE(["x$with_musa"],
                    [xyes|xguess], [musa_root=/usr/local/musa],
                    [musa_root="$with_musa"])
            MUSA_CPPFLAGS="-I$musa_root/include"
            MUSA_LDFLAGS="-L$musa_root/lib -L$musa_root/lib64"

            save_CPPFLAGS="$CPPFLAGS"
            save_LDFLAGS="$LDFLAGS"
            save_LIBS="$LIBS"

            CPPFLAGS="$MUSA_CPPFLAGS $CPPFLAGS"
            LDFLAGS="$MUSA_LDFLAGS $LDFLAGS"
            LIBS="-lmusart -lmusa $LIBS"
            AC_LINK_IFELSE([AC_LANG_PROGRAM([[
                #include <musa.h>
                #include <musa_runtime_api.h>
            ]], [[
                char bdf[32];
                int device = 0;
                MUdeviceptr base = 0;
                MUcontext context = 0;
                musaStream_t stream = 0;
                musaEvent_t event = 0;
                size_t size = 0;
                musaGetDeviceCount(&device);
                musaDeviceGetPCIBusId(bdf, sizeof(bdf), device);
                musaGetDevice(&device);
                musaSetDevice(device);
                muPointerGetAttribute(&device, MU_POINTER_ATTRIBUTE_DEVICE_ORDINAL,
                                      base);
                muMemGetAddressRange(&base, &size, base);
                muCtxGetCurrent(&context);
                muCtxPushCurrent(context);
                muCtxPopCurrent(&context);
                muMemHostRegister(0, size, MU_MEMHOSTREGISTER_PORTABLE);
                muMemHostUnregister(0);
                musaStreamCreateWithFlags(&stream, musaStreamNonBlocking);
                muStreamGetCtx((MUstream)stream, &context);
                muStreamSynchronize((MUstream)stream);
                musaMemcpyAsync(0, 0, size, musaMemcpyDeviceToDevice, stream);
                musaEventCreateWithFlags(&event, musaEventDisableTiming);
                musaEventRecord(event, stream);
                muEventQuery((MUevent)event);
                musaEventDestroy(event);
                musaStreamSynchronize(stream);
                musaStreamDestroy(stream);
            ]])], [musa_happy=yes])
            AS_IF([test "x$musa_happy" = "xyes"], [
                AC_LINK_IFELSE(
                    [AC_LANG_PROGRAM(
                        [[#include <stddef.h>
                          #include <musa.h>
                          #include <musa_runtime_api.h>]],
                        [[void *address = 0;
                          size_t size = 0;
                          size_t pitch = 0;
                          MUdeviceptr base = 0;
                          musaMallocPitch(&address, &pitch, size, 1);
                          muMemAlloc_v2(&base, size);
                          muMemAllocPitch_v2(&base, &pitch, size, 1, 1);
                          muMemAllocManaged(&base, size, 0);
                          muMemFree_v2(base);
                          return 0;]])],
                    [AC_DEFINE([HAVE_MUSA_MEM_ALLOC_V2], [1],
                               [MUSA _v2/pitch/managed allocation APIs are available])],
                    [AC_MSG_NOTICE([MUSA _v2/pitch/managed allocation APIs not found; \
the corresponding memory hooks will be skipped])])
            ])
            AS_IF([test "x$musa_happy" = "xyes"], [
                AC_LINK_IFELSE(
                    [AC_LANG_PROGRAM(
                        [[#include <stddef.h>
                          #include <musa.h>
                          #include <musa_runtime_api.h>]],
                        [[void *address = 0;
                          size_t size = 0;
                          musaStream_t runtime_stream = 0;
                          musaMemPool_t runtime_pool = 0;
                          MUstream driver_stream = 0;
                          MUmemoryPool driver_pool = 0;
                          MUdeviceptr base = 0;
                          musaMallocAsync(&address, size, runtime_stream);
                          musaMallocFromPoolAsync(&address, size,
                                                  runtime_pool,
                                                  runtime_stream);
                          musaFreeAsync(address, runtime_stream);
                          muMemAllocAsync(&base, size, driver_stream);
                          muMemAllocFromPoolAsync(&base, size, driver_pool,
                                                  driver_stream);
                          muMemFreeAsync(base, driver_stream);
                          return 0;]])],
                    [AC_DEFINE([HAVE_MUSA_MEM_POOL_ALLOC], [1],
                               [MUSA async/pool allocation APIs are available])],
                    [AC_MSG_NOTICE([MUSA async/pool allocation APIs not found; \
the corresponding memory hooks will be skipped])])
            ])
            AS_IF([test "x$musa_happy" = "xyes"], [
                AC_CHECK_DECLS(
                    [MU_MEM_RANGE_HANDLE_TYPE_DMA_BUF_FD],
                    [AC_LINK_IFELSE(
                        [AC_LANG_PROGRAM(
                            [[#include <musa.h>]],
                            [[int fd = -1;
                              int supported = 0;
                              muDeviceGetAttribute(
                                  &supported,
                                  MU_DEVICE_ATTRIBUTE_DMA_BUF_SUPPORTED,
                                  0);
                              return (int)muMemGetHandleForAddressRange(
                                  &fd, 0, 0,
                                  MU_MEM_RANGE_HANDLE_TYPE_DMA_BUF_FD,
                                  0);]])],
                        [AC_DEFINE(
                            [HAVE_MUSA_DMABUF], [1],
                            [MUSA supports DMA-BUF export])],
                        [])],
                    [],
                    [[#include <musa.h>]])
            ])
            LIBS="$save_LIBS"
            CPPFLAGS="$save_CPPFLAGS"
            LDFLAGS="$save_LDFLAGS"

            AS_IF([test "x$musa_happy" = "xyes"], [
                AC_DEFINE([HAVE_MUSA], [1], [Enable MUSA support])
                AC_SUBST([MUSA_CPPFLAGS])
                AC_SUBST([MUSA_LDFLAGS])
                AC_SUBST([MUSA_LIBS], ["-lmusart -lmusa"])
            ], [
                AS_IF([test "x$with_musa" != "xguess"], [
                    AC_MSG_ERROR([MUSA support requires runtime and driver libraries])
                ], [
                    AC_MSG_WARN([MUSA runtime or driver library not found])
                ])
            ])
        ])

        musa_checked=yes
        AM_CONDITIONAL([HAVE_MUSA], [test "x$musa_happy" = "xyes"])
    ])
])
