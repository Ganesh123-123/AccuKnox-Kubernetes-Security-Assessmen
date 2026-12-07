# Kubernetes-Based DVWA Deployment and Security Vulnerability Demonstration

> **AccuKnox Technical Assessment — Solution Engineer Trainee**  
> A structured, locally isolated Kubernetes security lab demonstrating Damn Vulnerable Web Application (DVWA) deployment on Minikube, controlled OWASP vulnerability demonstrations (SQL Injection, XSS, Command Injection), Kubernetes defense-in-depth mitigations, and a technical briefing on Kubernetes attack vectors and Falco vs. KubeArmor.

---

## 1. Project Overview

This project provides a reproducible local Kubernetes lab environment on Windows 11 using **Docker Desktop**, **Minikube**, and **kubectl**. It deploys **DVWA** inside an isolated `dvwa` namespace exposed strictly via `ClusterIP` and `kubectl port-forward` (`localhost` only), executes controlled non-destructive demonstrations of three classic web vulnerabilities, and maps each risk to Kubernetes-native and runtime security controls.

---

## 2. Problem Statement

Modern cloud-native applications frequently combine legacy or vulnerable application code with container orchestration platforms. Without strict isolation, resource bounds, least-privilege IAM/RBAC, network segmentation, and runtime enforcement, a single web vulnerability (such as OS Command Injection) can escalate into container compromise, credential theft, or cluster-wide lateral movement. Solution Engineers must understand both **how application vulnerabilities are exploited** and **how Kubernetes and runtime security tools (Falco, KubeArmor) mitigate them**.

---

## 3. Project Objectives

1. Provision a reproducible local Kubernetes cluster using Minikube (`--driver=docker`) on Windows 11.
2. Deploy DVWA with namespace isolation, resource requests/limits, HTTP readiness/liveness probes, and zero public network exposure.
3. Demonstrate and document **SQL Injection**, **Cross-Site Scripting (XSS)**, and **OS Command Injection** exclusively against the local `localhost` lab using harmless test payloads.
4. Analyze Kubernetes-native mitigations (RBAC, Network Policies, Pod Security Standards, Container Security Context, Image Security, Secrets Management) and runtime security engines (**Falco** vs. **KubeArmor**).
5. Deliver a 10-minute technical presentation covering the Top 5 Kubernetes Security Attack Vectors and Falco vs. KubeArmor.

---

## 4. Technologies Used

| Category | Technology |
| :--- | :--- |
| **Operating System & Shell** | Windows 11, PowerShell 5.1+ |
| **Container Runtime** | Docker Desktop (WSL 2 backend) |
| **Local Kubernetes** | Minikube (`v1.39.0`), `kubectl` (`v1.36.1`) |
| **Target Lab Application** | Damn Vulnerable Web Application (`vulnerables/web-dvwa:latest`) |
| **Presentation Tooling** | Python 3.14, `python-pptx` |
| **Runtime Security Analysis** | Falco (detection/auditing), KubeArmor (inline LSM enforcement) |

---

## 5. Architecture Explanation

DVWA is deployed inside a dedicated `dvwa` namespace using a `ClusterIP` Service so that it is never bound to a public IP or external load balancer. All host browser traffic reaches the pod strictly over a local loopback tunnel (`127.0.0.1:8080`) created by `kubectl port-forward`.

```text
Windows 11 Browser (http://localhost:8080)
        │
        ▼ (kubectl port-forward -n dvwa svc/dvwa-service 8080:80)
Minikube Cluster (--driver=docker)
        │
        └── Namespace: dvwa (Pod Security audit/warn: restricted)
                ├── Service: dvwa-service (ClusterIP:80)
                └── Deployment: dvwa (replicas: 1, automountServiceAccountToken: false)
                        └── Pod: vulnerables/web-dvwa:latest (CPU/Mem limits + HTTP probes)
```

For full architectural details, see [documentation/architecture.md](documentation/architecture.md).

---

## 6. Prerequisites

- **Windows 11** with **WSL 2** enabled (`wsl --install` in an elevated Administrator PowerShell)
- **Docker Desktop** running with the WSL 2 engine active
- **kubectl** CLI installed
- **Minikube** installed (`v1.39.0`+)

---

## 7. Installation Instructions

1. Open an **Administrator PowerShell** if WSL 2 is not yet installed and run:
   ```powershell
   wsl --install
   ```
   *(Restart Windows if prompted, then launch **Docker Desktop** and wait until the engine is running.)*
2. Verify CLI prerequisites and start the Minikube cluster:
   ```powershell
   .\scripts\setup.ps1
   ```
   Or manually:
   ```powershell
   docker info --format "{{.ServerVersion}}"
   minikube start --driver=docker
   kubectl cluster-info
   kubectl get nodes -o wide
   ```

Detailed installation steps are available in [documentation/installation-guide.md](documentation/installation-guide.md).

---

## 8. Kubernetes Deployment Procedure

Apply the manifests in order (or run `.\scripts\deploy.ps1`):

```powershell
kubectl apply -f kubernetes/namespace.yaml
kubectl apply -f kubernetes/deployment.yaml
kubectl apply -f kubernetes/service.yaml
kubectl rollout status deployment/dvwa -n dvwa --timeout=300s
kubectl get all -n dvwa
```

Manifest breakdown:
- [kubernetes/namespace.yaml](kubernetes/namespace.yaml): Creates the `dvwa` namespace with Pod Security Standards `audit`/`warn` labels.
- [kubernetes/deployment.yaml](kubernetes/deployment.yaml): Deploys `vulnerables/web-dvwa:latest` with CPU/memory requests & limits, `/login.php` HTTP readiness/liveness probes, and `automountServiceAccountToken: false`.
- [kubernetes/service.yaml](kubernetes/service.yaml): Exposes port `80` internally via `ClusterIP`.

---

## 9. DVWA Access Instructions

1. Start local port-forwarding:
   ```powershell
   kubectl port-forward -n dvwa svc/dvwa-service 8080:80
   ```
2. Open `http://localhost:8080` in your browser.
3. Log in with the default lab credentials (`admin` / `password`).
4. On `/setup.php`, click **Create / Reset Database**, then log back in.
5. Go to **DVWA Security** in the left menu and set the security level to **Low** for the controlled demonstrations.

---

## 10. Three Vulnerability Demonstrations

All demonstrations are strictly local (`http://localhost:8080`), non-destructive, and documented with payloads, root causes, and secure fixes:

| Vulnerability | Module | Harmless Test Payload | Detailed Guide |
| :--- | :--- | :--- | :--- |
| **A. SQL Injection** | `/vulnerabilities/sqli/` | `1' OR '1'='1` | [documentation/sql-injection.md](documentation/sql-injection.md) |
| **B. Cross-Site Scripting (XSS)** | `/vulnerabilities/xss_r/` & `/vulnerabilities/xss_s/` | `<script>alert('DVWA-XSS-Lab')</script>` | [documentation/xss.md](documentation/xss.md) |
| **C. OS Command Injection** | `/vulnerabilities/exec/` | `127.0.0.1; id; hostname` | [documentation/command-injection.md](documentation/command-injection.md) |

---

## 11. Security Mitigation Techniques

- **Application Layer:** Parameterized queries (SQLi), context-aware output encoding & CSP (XSS), strict input allowlisting & shell-free process APIs (Command Injection).
- **Kubernetes Layer:** Least-privilege RBAC + `automountServiceAccountToken: false`, default-deny `NetworkPolicy` (with Cilium/Calico), Pod Security Standards (`Restricted`), hardened `securityContext`, distroless/scanned container images, and externalized Secrets management.
- **Runtime Layer:** Behavioral detection with **Falco** vs. inline kernel LSM prevention with **KubeArmor**.

See [documentation/security-mitigations.md](documentation/security-mitigations.md) and the slide deck at [presentation/AccuKnox-Technical-Presentation.pptx](presentation/AccuKnox-Technical-Presentation.pptx).

---

## 12. Screenshots and Evidence References

Captured screenshots from the live local lab belong in `evidence/screenshots/`:
- `evidence/screenshots/sqli-demo.png` *(Pending live cluster verification)*
- `evidence/screenshots/xss-reflected-demo.png` *(Pending live cluster verification)*
- `evidence/screenshots/command-injection-demo.png` *(Pending live cluster verification)*

---

## 13. Troubleshooting

- **Docker Desktop fails to start (`wsl is not installed`):** Run `wsl --install` in an elevated Administrator PowerShell, reboot if requested, and relaunch Docker Desktop.
- **Pod stuck in `ImagePullBackOff`:** Inspect `kubectl describe pod -n dvwa` and verify internet connectivity to Docker Hub.
- **`localhost:8080` refuses connections:** Ensure `kubectl port-forward -n dvwa svc/dvwa-service 8080:80` is actively running in a PowerShell window.

---

## 14. Cleanup Instructions

To remove all DVWA Kubernetes resources:

```powershell
.\scripts\cleanup.ps1
```

To also stop or delete the Minikube cluster:

```powershell
.\scripts\cleanup.ps1 -StopMinikube
# or
.\scripts\cleanup.ps1 -DeleteMinikube
```

---

## 15. Validation Status

| Component | Status | Notes |
| :--- | :--- | :--- |
| Project Structure, `.gitignore`, & Scripts | **Created & Syntax-Checked** | PowerShell scripts parsed cleanly |
| Kubernetes Manifests (`namespace`, `deployment`, `service`) | **Created (Not Yet Deployed)** | Waiting on WSL 2 + Docker Desktop startup |
| Technical Presentation (`AccuKnox-Technical-Presentation.pptx`) | **Completed** | 10 slides with diagrams, tables, speaker notes, and references |
| Minikube Cluster (`--driver=docker`) | **Pending User Action** | Docker Desktop requires `wsl --install` (Administrator PowerShell) |
| Live DVWA Deployment & 3 Vulnerability Demos | **Pending User Action** | Blocked until Docker Desktop + Minikube start |

---

## 16. Conclusion

This repository demonstrates end-to-end engineering rigor across local Kubernetes isolation, OWASP vulnerability analysis, defense-in-depth cluster hardening, and runtime security evaluation comparing Falco and KubeArmor for AccuKnox's Solution Engineer Trainee assessment.
