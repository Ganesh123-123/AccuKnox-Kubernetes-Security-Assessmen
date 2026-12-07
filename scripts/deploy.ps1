<#
.SYNOPSIS
    Deploys DVWA into the local Minikube Kubernetes cluster.
.PARAMETER PortForward
    Optional switch to immediately start localhost port-forwarding on port 8080.
#>
param(
    [switch]$PortForward
)

$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $PSScriptRoot
$K8sDir = Join-Path $RepoRoot "kubernetes"

Write-Host "=== Deploying DVWA to Local Kubernetes Cluster ===" -ForegroundColor Cyan

# 1. Verify cluster connectivity
kubectl get nodes | Out-Null
if ($LASTEXITCODE -ne 0) {
    Write-Error "Cannot connect to Kubernetes cluster. Run scripts/setup.ps1 first."
}

# 2. Apply manifests in order
Write-Host "`nApplying Namespace..." -ForegroundColor Yellow
kubectl apply -f (Join-Path $K8sDir "namespace.yaml")

Write-Host "Applying Deployment..." -ForegroundColor Yellow
kubectl apply -f (Join-Path $K8sDir "deployment.yaml")

Write-Host "Applying Service (ClusterIP - localhost only)..." -ForegroundColor Yellow
kubectl apply -f (Join-Path $K8sDir "service.yaml")

# 3. Wait for DVWA deployment rollout
Write-Host "`nWaiting for DVWA pod to become Ready (this may take a minute on first image pull)..." -ForegroundColor Yellow
kubectl rollout status deployment/dvwa -n dvwa --timeout=300s
if ($LASTEXITCODE -ne 0) {
    Write-Error "DVWA deployment did not become Ready in time. Run 'kubectl describe pods -n dvwa' to troubleshoot."
}

# 4. Show status
Write-Host "`nCurrent DVWA Kubernetes Resources:" -ForegroundColor Cyan
kubectl get all -n dvwa

Write-Host "`n[SUCCESS] DVWA is deployed and running inside namespace 'dvwa'." -ForegroundColor Green
Write-Host "To access DVWA locally at http://localhost:8080, run:" -ForegroundColor White
Write-Host "  kubectl port-forward -n dvwa svc/dvwa-service 8080:80" -ForegroundColor Yellow

if ($PortForward) {
    Write-Host "`nStarting port-forward on http://localhost:8080 (Press Ctrl+C to stop)..." -ForegroundColor Cyan
    kubectl port-forward -n dvwa svc/dvwa-service 8080:80
}
