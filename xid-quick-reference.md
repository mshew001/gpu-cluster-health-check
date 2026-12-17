# Top 10 Xid Errors: Quick Reference

*Free cheat sheet from Minda Shewangizaw, part of [gpu-cluster-health-check](https://github.com/mshew001/gpu-cluster-health-check)*

Xid errors are messages from the NVIDIA driver in the kernel log. They look like this:

```
NVRM: Xid (PCI:0000:3b:00): 79, pid=2143, name=python, GPU has fallen off the bus.
```

Find them with:

```bash
dmesg -T | grep -i xid
journalctl -k -b | grep -i xid
```

The PCI address tells you which GPU. The number after it is the Xid code.

| Xid | What it usually means | What to check first |
|---|---|---|
| 13 | Graphics engine exception. Often an application problem, sometimes hardware. | Which job was running? Does it happen again with other jobs? |
| 31 | GPU memory page fault. The application touched memory it shouldn't. | Application logs and CUDA errors. Usually a bug in the code. |
| 43 | GPU stopped processing, often after an application error. | Earlier errors in the job log. |
| 45 | Preemptive cleanup after an application was aborted. | The error that came before it. |
| 48 | Double-bit ECC error. | ECC counters and row remapping status. |
| 63 | ECC page retirement or row remapping event. | Remapped row counts and whether they keep growing. |
| 64 | ECC page retirement or row remapping recording failure. | Row remapping failure flag. |
| 74 | NVLink error. | `nvidia-smi nvlink -s` and `nvidia-smi nvlink -e`. |
| 79 | GPU has fallen off the bus. The driver lost contact with the GPU. | Drain the node, collect logs, reboot or power cycle. If it repeats, suspect hardware. |
| 119 | GSP RPC timeout. | Driver version and release notes. Reset or reboot if it persists. |

A few habits that help:

- Collect logs before rebooting. A reboot clears the kernel log.
- If the same Xid follows one GPU across different jobs, suspect hardware. If it follows one job across different GPUs, suspect the software.
- Check the current NVIDIA Xid Errors documentation for codes not listed here, since meanings can differ between GPU generations.

Useful commands:

```bash
nvidia-smi -L
nvidia-smi -q | grep -iE 'ecc|remap' 
nvidia-smi --query-gpu=index,pci.bus_id --format=csv
```

Based on the public NVIDIA Xid Errors documentation. This is a quick reference, not a replacement for the full catalog.
