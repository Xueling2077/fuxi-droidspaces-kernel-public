#include <linux/sched.h>
#include <linux/cred.h>
#include <linux/cgroup.h>
#include <linux/user_namespace.h>
#include <linux/ipc_namespace.h>
#include <linux/skbuff.h>
#include <linux/netdevice.h>
#include <net/net_namespace.h>
#include <linux/mm_types.h>
#include <linux/mmzone.h>
#include <linux/usb.h>
#include <linux/blkdev.h>
#include <linux/fs.h>
#include <linux/virtio.h>
#include "sched/sched.h"
#define PROBE(t) struct t probe_##t
PROBE(task_struct);
PROBE(cred);
PROBE(cgroup);
PROBE(css_set);
PROBE(user_namespace);
PROBE(ucounts);
PROBE(net);
PROBE(sk_buff);
PROBE(skb_ext);
PROBE(net_device);
PROBE(mm_struct);
PROBE(lruvec);
PROBE(page);
PROBE(usb_device);
PROBE(request_queue);
PROBE(inode);
PROBE(file);
PROBE(virtio_device);
PROBE(rq);
PROBE(cfs_rq);
PROBE(task_group);
PROBE(ipc_namespace);
PROBE(ipc_ids);
