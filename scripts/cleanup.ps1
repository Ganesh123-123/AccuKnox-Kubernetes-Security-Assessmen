<#
.SYNOPSIS
    Removes DVWA resources from the local Kubernetes cluster and optionally stops/deletes Minikube.
.PARAMETER StopMinikube
    Stops the Minikube cluster after removing the dvwa namespace.
.PARAMETER DeleteMinikube
    Deletes the entire Minikube cluster profile.
#>
param(
    [switch]$StopMinikube,
    [switch]$DeleteMinikube
)

$ErrorActionPreference = "Stop"

Write-Host "=== Cleaning Up DVWA Kubernetes Resources ===" -ForegroundColor Cyan

Write-Host "Deleting namespace 'dvwa' (includes Deployment, Pods, and Service)..." -ForegroundColor Yellow
kubectl delete namespace dvwa --ignore-not-found=true

if ($DeleteMinikube) {
    Write-Host "`nDeleting Minikube cluster..." -ForegroundColor Yellow
    minikube delete
} elseif ($StopMinikube) {
    Write-Host "`nStopping Minikube cluster..." -ForegroundColor Yellow
    minikube stop
}

Write-Host "`n[SUCCESS] Cleanup completed." -ForegroundColor Green
