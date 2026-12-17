/*
 * Copyright (C) MThreads 2026. ALL RIGHTS RESERVED.
 *
 * See file LICENSE for terms.
 */

#include "test_p2p_rma.h"

#include <musa_runtime_api.h>

class test_musa_copy : public uct_p2p_rma_test {
public:
    struct flush_completion {
        uct_completion_t uct;
        unsigned         calls;

        flush_completion() : calls(0)
        {
            uct.func   = complete;
            uct.count  = 1;
            uct.status = UCS_OK;
        }

        static void complete(uct_completion_t *comp)
        {
            flush_completion *self = ucs_container_of(
                    comp, flush_completion, uct);
            ++self->calls;
        }
    };

    static std::vector<const resource*>
    enum_resources(const std::string &tl_name)
    {
        std::vector<const resource*> resources =
                uct_p2p_rma_test::enum_resources(tl_name);
        std::vector<const resource*> result;

        for (const resource *rsc : resources) {
            const p2p_resource *p2p_rsc =
                    dynamic_cast<const p2p_resource*>(rsc);
            if ((p2p_rsc != NULL) && p2p_rsc->loopback) {
                result.push_back(rsc);
            }
        }

        return result;
    }
};

UCS_TEST_SKIP_COND_P(test_musa_copy, data_path_preserves_runtime_error,
                     !check_caps(UCT_IFACE_FLAG_PUT_ZCOPY))
{
    mapped_buffer sendbuf(4096, SEED1, sender(), 0, UCS_MEMORY_TYPE_HOST);
    mapped_buffer recvbuf(4096, SEED2, receiver(), 0, UCS_MEMORY_TYPE_MUSA);
    uct_iov_t iov = {sendbuf.ptr(), sendbuf.length(), sendbuf.memh(), 0, 1};
    flush_completion completion;
    musaError_t error;

    /* Poison the runner-visible runtime last-error, then verify that a
     * successful data path does not consume or overwrite it. */
    EXPECT_NE(musaSuccess, musaSetDevice(-1));
    error = musaPeekAtLastError();
    UCS_TEST_SCOPE_EXIT() {
        (void)musaGetLastError();
    } UCS_TEST_SCOPE_EXIT_END

    ASSERT_NE(musaSuccess, error);
    ASSERT_EQ(UCS_OK,
              uct_ep_put_zcopy(sender_ep(), &iov, 1, recvbuf.addr(),
                               recvbuf.rkey(), &completion.uct));
    flush();

    EXPECT_EQ(0u, completion.calls);
    EXPECT_EQ(error, musaPeekAtLastError());
    recvbuf.pattern_check(SEED1);
}

_UCT_INSTANTIATE_TEST_CASE(test_musa_copy, musa_copy)
