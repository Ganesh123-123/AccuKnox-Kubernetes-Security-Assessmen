# Kubernetes Security Analysis & Mitigations

This document analyzes how Kubernetes-native security controls and runtime security engines (Falco and KubeArmor) mitigate the risks demonstrated in the local DVWA lab (SQL Injection, Cross-Site Scripting, and Command Injection).

> **Scope & Honesty Note:** Unless explicitly marked as deployed in `kubernetes/`, the hardening controls and runtime security tools (Falco, KubeArmor, NetworkPolicies) discussed below are **architectural recommendations and reference designs** rather than active components in the minimal local lab.

---

## 1. Defense-in-Depth Mapping to DVWA Vulnerabilities

| Vulnerability | Application-Layer Root Cause | Kubernetes / Infrastructure Risk if Exploited | Mitigating Kubernetes & Runtime Controls |
| :--- | :--- | :--- | :--- |
| **SQL Injection** | Unparameterized SQL query concatenates user input. | Database exfiltration, credential theft, potential file write (`INTO OUTFILE`). | Network Policies (restrict DB egress), Secrets Management (rotate/scope DB creds), Read-Only Root Filesystem. |
| **Cross-Site Scripting (XSS)** | Unescaped output reflected/stored into HTML DOM. | Session cookie theft (`admin` session hijack), unauthorized admin actions in DVWA. | `HttpOnly` cookies (app layer), Ingress/WAF headers (CSP), RBAC & token isolation if attacker pivots to admin features. |
| **Command Injection** | Untrusted input passed directly to OS shell (`shell_exec`). | **Remote Code Execution (RCE)** inside the container, lateral movement, cryptomining, reverse shells, Kubernetes API probing. | `automountServiceAccountToken: false`, Pod Security Standards, non-root `securityContext`, `drop: ["ALL"]`, NetworkPolicy egress block, **Falco / KubeArmor** runtime blocking. |

---

## 2. Core Kubernetes Security Controls

### A. Kubernetes RBAC (Role-Based Access Control)
- **What it does:** Restricts which identities (Users, Groups, ServiceAccounts) can perform which verbs (`get`, `list`, `create`, `exec`) on which API resources (`pods`, `secrets`, `deployments`).
- **How it reduces risk here:**
  - If an attacker gains shell access inside the DVWA pod via Command Injection, the first post-exploitation step is typically checking `/var/run/secrets/kubernetes.io/serviceaccount/token` to query the Kubernetes API.
  - Our `kubernetes/deployment.yaml` explicitly sets `automountServiceAccountToken: false`, preventing token exposure.
  - In production, workloads should use a dedicated `ServiceAccount` bound via `Role`/`RoleBinding` (namespace-scoped) with least-privilege permissions — never `cluster-admin`.

### B. Network Policies
- **What it does:** Acts as a L3/L4 firewall inside the cluster controlling ingress and egress traffic between Pods, Namespaces, and external IP CIDR blocks.
- **How it reduces risk here:**
  - **Blocks Reverse Shells & C2:** A default-deny egress `NetworkPolicy` prevents a compromised DVWA pod (via Command Injection) from initiating outbound TCP connections to an attacker's C2 server or downloading payloads (`curl`/`wget`).
  - **Restricts Lateral Movement:** Ingress rules ensure only the intended reverse proxy/Ingress controller can reach DVWA on port `80`, and DVWA can only talk to its designated database port (`3306`).
  - *Note:* Kubernetes' default CNI in minimal setups (`kindnet` / basic bridge) does not enforce `NetworkPolicy` unless a policy-capable CNI such as **Calico** or **Cilium** is enabled (e.g., `minikube start --driver=docker --cni=cilium` or `--cni=calico`).

### C. Pod Security Standards (PSS) & Admission
- **What it does:** Built-in Kubernetes admission control (`PodSecurity` admission) offering three profiles: `Privileged`, `Baseline`, and `Restricted`.
- **How it reduces risk here:**
  - Enforcing `restricted` blocks privileged containers, host namespace sharing (`hostNetwork`, `hostPID`, `hostIPC`), hostPath mounts, privilege escalation, and running as `root`.
  - In `kubernetes/namespace.yaml`, we apply `audit: restricted` and `warn: restricted` so cluster operators receive warnings when legacy containers (like `vulnerables/web-dvwa`, which runs Apache + MariaDB as `root`) violate hardened standards without breaking the demonstration lab.

### D. Container Security Context
- **What it does:** Pod- and container-level fields (`runAsNonRoot`, `runAsUser`, `allowPrivilegeEscalation`, `readOnlyRootFilesystem`, `capabilities`, `seccompProfile`) restrict Linux kernel privileges granted to a process.
- **Hardened Pattern (for production web apps):**
  ```yaml
  securityContext:
    runAsNonRoot: true
    runAsUser: 10001
    allowPrivilegeEscalation: false
    readOnlyRootFilesystem: true
    capabilities:
      drop: ["ALL"]
    seccompProfile:
      type: RuntimeDefault
  ```
- **Why it helps against Command Injection:** Even if RCE occurs, an attacker cannot install packages (`apt`/`apk`), overwrite web binaries, gain `sudo`/setuid escalation, or use dangerous Linux syscalls.

### E. Image Security
- **Best Practices:**
  - **Use minimal/distroless base images:** Production images should omit shells (`/bin/sh`, `/bin/bash`) and utilities (`nc`, `curl`, `wget`). If no shell exists inside the container, OS Command Injection payloads invoking `/bin/sh -c` fail immediately.
  - **Pin immutable digests / version tags:** Avoid `:latest` in production; verify image signatures (e.g., Sigstore/Cosign).
  - **Vulnerability scanning:** Scan images in CI/CD with tools like **Trivy** or **Grype** before deployment.

### F. Secrets Management
- **Best Practices:**
  - Never hardcode database passwords or API keys in `Deployment` manifests or Dockerfiles.
  - Store sensitive values in external secret managers (HashiCorp Vault, AWS Secrets Manager, Azure Key Vault) synced via **External Secrets Operator** or **CSI Secrets Store Driver**, and enable encryption at rest (`EncryptionConfiguration`) for Kubernetes `etcd`.
  - Limit Secret access using RBAC so only the specific Pod's `ServiceAccount` can read its credentials.

---

## 3. Runtime Security Monitoring: Falco vs. KubeArmor

Application firewalls and static Pod specs cannot stop every zero-day or logic flaw (such as SQLi or Command Injection in PHP code). Runtime security tools observe live kernel and system behavior inside running Pods.

### How Falco Helps (Detection & Alerting)
- **Architecture:** Developed by Sysdig (CNCF Graduated). Uses an **eBPF probe** or kernel module to capture Linux system calls (`execve`, `openat`, `connect`) and enriches them with Kubernetes metadata (Pod name, Namespace, Labels).
- **In this DVWA scenario:** If an attacker executes `; id` or spawns `/bin/sh -c "whoami"` via DVWA's Command Injection page, **Apache (`apache2` / `www-data`) spawning a shell** immediately triggers Falco's built-in rule *"Terminal shell in container"* or *"Web application spawned shell"*, sending a high-severity alert to SIEM / Slack / Prometheus.
- **Limitation:** Falco is primarily a **detection and alerting** engine — it notifies security teams *after* the suspicious syscall occurs (unless paired with external response engines like Falco Talon/Sidekick).

### How KubeArmor Helps (Inline Prevention & Enforcement)
- **Architecture:** Created by **AccuKnox** (CNCF Sandbox). Combines **eBPF** (for observability/telemetry) with **Linux Security Modules (LSMs)** such as **AppArmor**, **SELinux**, or **BPFLSM** to **enforce** policies directly inside the Linux kernel before a syscall completes.
- **In this DVWA scenario:** A `KubeArmorPolicy` scoped to `app: dvwa` can explicitly allow only `/usr/sbin/apache2` and `/usr/sbin/mysqld` while **blocking** execution of `/bin/sh`, `/bin/bash`, `/usr/bin/curl`, or `/usr/bin/whoami`, and blocking read access to `/etc/shadow` or `/var/run/secrets/`.
- **Impact:** Even though DVWA's PHP code contains an unpatched `shell_exec()` vulnerability, **KubeArmor blocks the OS command execution at the kernel level in real time** (`Permission denied`), turning a critical RCE into a failed attempt.

### Quick Summary Comparison

| Dimension | Falco | KubeArmor |
| :--- | :--- | :--- |
| **Primary Focus** | Threat **Detection & Alerting** | Inline **Prevention / Zero-Trust Enforcement** + Telemetry |
| **Enforcement Mechanism** | Alerts on syscalls (does not natively block at kernel LSM layer) | Enforces via **LSMs (AppArmor / SELinux / BPFLSM)** + eBPF |
| **Policy Language** | YAML detection rules (Sysdig-style expressions) | Kubernetes-native CRDs (`KubeArmorPolicy`, `KubeArmorHostPolicy`) |
| **Effect on DVWA Command Injection** | Detects and alerts when `apache2` spawns `/bin/sh` or `id` | **Blocks** `/bin/sh`, `cat /etc/passwd`, or outbound tools from running inside the pod |
