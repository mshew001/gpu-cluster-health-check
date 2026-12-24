# gpu-cluster-health-check

A small, free health check for NVIDIA GPU nodes. One script tells you if the GPUs are visible, whether ECC or row remapping looks wrong, if a PCIe link is narrower than it should be, and whether the kernel log has Xid errors. It also comes with a short Xid cheat sheet and four starter Prometheus alert rules.

![GPU Cluster Health Check terminal demo](assets/demo.gif)

By Minda Shewangizaw. Generic material based on public NVIDIA documentation.

> Note: the script was checked with shellcheck and tried with mock commands on a machine without GPUs. It has not been run on real GPU hardware yet, so try it on a test node first.

## Quickstart

```bash
git clone https://github.com/mshew001/gpu-cluster-health-check.git
cd gpu-cluster-health-check
chmod +x gpu-quick-check.sh

sudo ./gpu-quick-check.sh            # check this node
sudo ./gpu-quick-check.sh -n 8       # also check that 8 GPUs are visible
```

Example output (from a mock run, not real hardware):

```
gpu-quick-check v1.0 on gpu01, 2026-12-17 23:00:05 UTC
--------------------------------------------------------------
[PASS] driver             driver 550.90.07
[PASS] gpu_count          8 GPU(s) visible
[PASS] persistence        GPU 0: enabled
...
[PASS] xid                no Xid errors in the kernel log
--------------------------------------------------------------
Result: PASS (0 fail, 0 warn)
```

Exit codes: 0 = PASS, 1 = WARN, 2 = FAIL, 3 = `nvidia-smi` missing or bad option. That makes it easy to use from cron or a monitoring wrapper.

Run it with sudo so it can read the kernel log. Without sudo it still checks the GPUs, and marks the Xid check as INFO.

## What's included

- `gpu-quick-check.sh`: GPU count, driver, persistence mode, ECC, row remapping failure, temperature, PCIe width, Xid errors and fallen-off-the-bus messages
- `xid-quick-reference.md`: the top 10 Xid errors and what to check first
- `sample-alerts.yml`: four starter Prometheus alert rules for DCGM Exporter metrics

## Starter alerts

If you already run Prometheus with NVIDIA DCGM Exporter, add `sample-alerts.yml` to your `rule_files`:

```yaml
rule_files:
  - sample-alerts.yml
```

Then reload Prometheus (`curl -X POST localhost:9090/-/reload`).

## Going further

The full **GPU Cluster Validation & Monitoring Kit** adds:

- `gpu-burnin-check.sh`: full node acceptance check with DCGM diagnostics levels 1 to 3, NVLink, power and throttling, text or JSON output
- `ib-fabric-check.sh`: InfiniBand link state, rate, error counters and GPU/HCA topology
- `nccl-bench-slurm.sh`: Slurm wrapper for NCCL `all_reduce_perf` with a bus bandwidth threshold check
- `slurm-gpu-healthcheck.sh`: Slurm health check that drains nodes with critical Xid, ECC or fallen-off-bus problems
- `collect-gpu-triage.sh`: one command to collect an incident bundle
- Prometheus + Alertmanager + Grafana Docker Compose stack, 18 alert rules and a GPU cluster dashboard
- Ansible playbooks for the exporters and the Slurm health check
- Four guides (Markdown and PDF): node acceptance checklist, Xid and DCGM triage runbook, NCCL and InfiniBand validation, monitoring and alerting

→ [GPU Cluster Validation & Monitoring Kit](https://mshew001.gumroad.com/l/zrgktq)

## License

MIT. See [LICENSE](LICENSE). NVIDIA, CUDA and DCGM are trademarks of NVIDIA Corporation. This project is independent and not affiliated with NVIDIA.

## More Free HPC & AI Infra Starters

Other free HPC and AI infra starters from me on GitHub:
- [slurm-docker-practice-lab](https://github.com/mshew001/slurm-docker-practice-lab): 3-node Slurm 24.11 cluster in Docker Compose for your laptop
- [hpc-ai-infra-interview-prep](https://github.com/mshew001/hpc-ai-infra-interview-prep): 25 HPC, Slurm and GPU interview questions with full answers
- [private-ai-server-starter](https://github.com/mshew001/private-ai-server-starter): self-hosted Ollama + Open WebUI starter, GPU preflight script and VRAM cheat sheet
All four full kits are in the [Complete HPC, GPU & Private AI Infrastructure Bundle](https://mshew001.gumroad.com/l/vilpea) for $89 ($136 if bought separately).

Want all four starters in one place offline? The free [HPC, GPU & AI Infra Quick-Reference Starter Pack ($0)](https://mshew001.gumroad.com/l/hpc-gpu-starter-pack) bundles the reference sheets from all four repos into a 17-page PDF handbook, along with the scripts.
