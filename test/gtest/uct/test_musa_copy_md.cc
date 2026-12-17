/*
 * Copyright (C) MThreads 2026. ALL RIGHTS RESERVED.
 *
 * See file LICENSE for terms.
 */

#include <common/mem_buffer.h>
#include <common/test.h>

#include <ucs/debug/memtrack_int.h>
#include <ucs/sys/math.h>
#include <ucs/sys/ptr_arith.h>
#include <ucs/sys/sys.h>

extern "C" {
#include <musa.h>
#include <musa_runtime_api.h>
#include <uct/api/uct.h>
#include <uct/api/v2/uct_v2.h>
#include <uct/base/uct_component.h>
#include <uct/musa/base/musa_base.h>
#include <uct/musa/musa_copy/musa_copy_md.h>
}


class test_musa_copy_md : public ucs::test {
protected:
    void init() override
    {
        ucs_status_t status;
        unsigned count;
        int device_count = 0;
        musaError_t error;

        ucs::test::init();
        error = musaGetDeviceCount(&device_count);
        if ((error != musaSuccess) || (device_count == 0)) {
            UCS_TEST_SKIP_R("MUSA runtime has no device");
        }

        status = uct_musa_copy_component.query_md_resources(
                &uct_musa_copy_component, &md_resources, &count);
        if (status != UCS_OK) {
            UCS_TEST_SKIP_R(std::string("MUSA MD resources are unavailable: ") +
                            ucs_status_string(status));
        }
        if (count == 0) {
            ucs_free(md_resources);
            md_resources = NULL;
            UCS_TEST_SKIP_R("MUSA MD has no resources");
        }

        status = uct_md_config_read(&uct_musa_copy_component, NULL, NULL,
                                    &md_config);
        ASSERT_UCS_OK(status);

        status = uct_md_open(&uct_musa_copy_component,
                             md_resources[0].md_name, md_config, &md);
        ASSERT_UCS_OK(status);
    }

    void cleanup() override
    {
        if (md != NULL) {
            uct_md_close(md);
            md = NULL;
        }
        if (md_config != NULL) {
            uct_config_release(md_config);
            md_config = NULL;
        }
        if (md_resources != NULL) {
            ucs_free(md_resources);
            md_resources = NULL;
        }
        ucs::test::cleanup();
    }

    uct_md_h                  md             = NULL;
    uct_md_config_t           *md_config     = NULL;
    uct_md_resource_desc_t    *md_resources  = NULL;
};

UCS_TEST_F(test_musa_copy_md, reject_managed_memory_detection)
{
    void *ptr;
    ucs_memory_type_t type;

    ASSERT_EQ(musaSuccess, musaMallocManaged(&ptr, 64, musaMemAttachGlobal));
    EXPECT_EQ(UCS_ERR_UNSUPPORTED, uct_md_detect_memory_type(md, ptr, 64,
                                                            &type));
    EXPECT_EQ(musaSuccess, musaFree(ptr));
}

UCS_TEST_F(test_musa_copy_md, host_detection_preserves_runtime_error)
{
    char buffer[64];
    ucs_memory_type_t mem_type;

    EXPECT_NE(musaSuccess, musaSetDevice(-1));
    musaError_t error = musaPeekAtLastError();
    UCS_TEST_SCOPE_EXIT() {
        (void)musaGetLastError();
    } UCS_TEST_SCOPE_EXIT_END

    ASSERT_NE(musaSuccess, error);
    ASSERT_UCS_OK(uct_md_detect_memory_type(md, buffer, sizeof(buffer),
                                           &mem_type));
    EXPECT_EQ(UCS_MEMORY_TYPE_HOST, mem_type);
    EXPECT_EQ(error, musaPeekAtLastError());
}

UCS_TEST_F(test_musa_copy_md, driver_address_range_matches_allocation)
{
    const size_t alloc_size = 1024;
    MUdeviceptr base        = 0;
    size_t size             = 0;
    void *address           = NULL;

    ASSERT_EQ(musaSuccess, musaMalloc(&address, alloc_size));
    ucs::handle<void*> allocation(address, [](void *address) {
        EXPECT_EQ(musaSuccess, musaFree(address));
    });

    ASSERT_EQ(MUSA_SUCCESS,
              muMemGetAddressRange(&base, &size, (MUdeviceptr)address));
    EXPECT_EQ((MUdeviceptr)address, base);
    EXPECT_EQ(alloc_size, size);
}

UCS_TEST_F(test_musa_copy_md, mem_query_preserves_allocation_for_overrun)
{
    mem_buffer buffer(1024, UCS_MEMORY_TYPE_MUSA);
    uct_md_mem_attr_t attr = {};

    attr.field_mask = UCT_MD_MEM_ATTR_FIELD_MEM_TYPE      |
                      UCT_MD_MEM_ATTR_FIELD_BASE_ADDRESS |
                      UCT_MD_MEM_ATTR_FIELD_ALLOC_LENGTH;
    ASSERT_UCS_OK(uct_md_mem_query(md,
                                  UCS_PTR_BYTE_OFFSET(buffer.ptr(), 1008),
                                  32, &attr));
    EXPECT_EQ(UCS_MEMORY_TYPE_MUSA, attr.mem_type);
    EXPECT_EQ(buffer.ptr(), attr.base_address);
    EXPECT_EQ(buffer.size(), attr.alloc_length);
}
