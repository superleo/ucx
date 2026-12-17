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
                size_t size = 0;
                musaGetDeviceCount(&device);
                musaDeviceGetPCIBusId(bdf, sizeof(bdf), device);
                musaGetDevice(&device);
                musaSetDevice(device);
                muPointerGetAttribute(&device, MU_POINTER_ATTRIBUTE_DEVICE_ORDINAL,
                                      base);
                muMemGetAddressRange(&base, &size, base);
            ]])], [musa_happy=yes])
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
