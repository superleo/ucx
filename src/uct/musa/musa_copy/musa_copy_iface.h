/*
 * Copyright (C) MThreads 2026. ALL RIGHTS RESERVED.
 * See file LICENSE for terms.
 */

#ifndef UCT_MUSA_COPY_IFACE_H
#define UCT_MUSA_COPY_IFACE_H

#include <uct/musa/base/musa_base.h>
#include <uct/base/uct_iface.h>

#define UCT_MUSA_COPY_TL_NAME "musa_copy"

typedef uint64_t uct_musa_copy_iface_addr_t;

typedef struct {
    int                              device;
    musaStream_t                     short_stream;
} uct_musa_copy_device_rsc_t;

typedef struct {
    uct_base_iface_t             super;
    uct_musa_copy_iface_addr_t   id;
    int                          device;
    unsigned                     num_devices;
    uct_musa_copy_device_rsc_t  *device_rscs;
    struct {
        double   latency;
        double   bandwidth;
    } config;
} uct_musa_copy_iface_t;

typedef struct {
    uct_iface_config_t super;
    double             latency;
    double             bandwidth;
} uct_musa_copy_iface_config_t;

uct_musa_copy_device_rsc_t *
uct_musa_copy_iface_get_device_rsc(uct_musa_copy_iface_t *iface, int device);

ucs_status_t
uct_musa_copy_iface_get_stream(uct_musa_copy_device_rsc_t *device_rsc,
                               musaStream_t *stream_p);

#endif
