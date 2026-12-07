# Architecture Overview

## 1. Design Goals

This lab deploys **Damn Vulnerable Web Application (DVWA)** inside a local **Minikube** Kubernetes cluster on Windows 11 using **Docker Desktop** as the container driver. Because DVWA is intentionally insecure by design, the architecture enforces strict local isolation:

- **No public IP or cloud exposure:** The Kubernetes `Service` uses `type: ClusterIP` instead of `NodePort` or `LoadBalancer`.
- **Loopback-only access:** Traffic from the host machine reaches the pod exclusively through `kubectl port-forward`, binding only to `127.0.0.1` (`localhost`).
- **Namespace & API isolation:** DVWA runs inside a dedicated `dvwa` namespace with `automountServiceAccountToken: false` so the pod does not receive Kubernetes API credentials.
- **Resource & health governance:** CPU/memory requests and limits prevent resource exhaustion, while HTTP readiness and liveness probes allow Kubernetes to monitor application health.

---

## 2. System & Kubernetes Architecture

```text
+-----------------------------------------------------------------------+
| Windows 11 Host                                                       |
|                                                                       |
|  [ Web Browser / curl ]                                               |
|           |                                                           |
|           | HTTP -> http://127.0.0.1:8080 (Loopback Only)             |
|           v                                                           |
|  [ kubectl port-forward -n dvwa svc/dvwa-service 8080:80 ]            |
+-----------------------------------------------------------------------+
            |
            | Tunneled via Kubernetes API Server (Docker Desktop Engine)
            v
+-----------------------------------------------------------------------+
| Minikube Single-Node Cluster (--driver=docker)                        |
|                                                                       |
|  +-----------------------------------------------------------------+  |
|  | Namespace: dvwa                                                 |  |
|  |                                                                 |  |
|  |  [ Service: dvwa-service ] (ClusterIP:80 -> TargetPort:80)      |  |
|  |           |                                                     |  |
|  |           v                                                     |  |
|  |  [ Deployment: dvwa ] (replicas: 1)                             |  |
|  |           |                                                     |  |
|  |           v                                                     |  |
|  |  [ Pod: dvwa-* ]                                                |  |
|  |    - automountServiceAccountToken: false                        |  |
|  |    - Container: vulnerables/web-dvwa:latest (Apache+PHP+MariaDB)|  |
|  |    - Requests: 250m CPU / 256Mi RAM                             |  |
|  |    - Limits:   500m CPU / 512Mi RAM                             |  |
|  |    - Probes:   httpGet /login.php:80 (Readiness & Liveness)     |  |
|  +-----------------------------------------------------------------+  |
+-----------------------------------------------------------------------+
```

---

## 3. Component Breakdown

| Component | File | Role |
| :--- | :--- | :--- |
| **Namespace** | `kubernetes/namespace.yaml` | Creates the `dvwa` namespace and configures `restricted` Pod Security Standard `audit`/`warn` labels for visibility. |
| **Deployment** | `kubernetes/deployment.yaml` | Manages 1 replica of `vulnerables/web-dvwa:latest`, sets resource bounds, disables service account token automounting, and configures HTTP health probes. |
| **Service** | `kubernetes/service.yaml` | Exposes port `80` internally via `ClusterIP`, ensuring the vulnerable app cannot be reached outside the cluster without explicit local port-forwarding. |
| **Automation Scripts** | `scripts/setup.ps1`, `deploy.ps1`, `cleanup.ps1` | Automate prerequisite verification, cluster startup, manifest deployment, and clean teardown on Windows PowerShell. |

---

## 4. Security Isolation Boundary

1. **Host Boundary:** Port forwarding binds to `127.0.0.1:8080` by default, preventing other devices on the local LAN from accessing DVWA.
2. **Cluster Boundary:** Using `ClusterIP` ensures Minikube does not allocate an external node port or cloud load balancer.
3. **Workload Boundary:** Disabling `automountServiceAccountToken` prevents an attacker who achieves Remote Code Execution (RCE) via Command Injection from immediately reading `/var/run/secrets/kubernetes.io/serviceaccount/token` to query the Kubernetes API.
4. **Control Plane Visibility:** Setting Pod Security Admission `audit` and `warn` labels to `restricted` on the `dvwa` namespace highlights where legacy containers (like DVWA running Apache/MariaDB as `root`) deviate from hardened Kubernetes security baselines.
