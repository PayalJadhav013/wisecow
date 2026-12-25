# Wisecow on Kubernetes

Fork of [nyrahul/wisecow](https://github.com/nyrahul/wisecow), containerised and
deployed to Kubernetes with TLS and a GitHub Actions CI/CD pipeline.

## Architecture

    client --HTTPS--> Service (443) --> Pod [ nginx :8443 --HTTP--> wisecow 127.0.0.1:4499 ]

## Change to the application

The original `nc` loop handled one connection at a time; in a local test only
2 of 10 concurrent requests succeeded. `wisecow.sh` now uses `socat` to start a
handler per connection and returns complete HTTP headers as plain text.

## Run locally with Docker

    docker build -t wisecow:local .
    docker run --rm -p 4499:4499 wisecow:local
    curl http://localhost:4499

## Deploy to kind or minikube

    docker build -t wisecow:local .
    kind load docker-image wisecow:local      # or: minikube image load wisecow:local
    kubectl apply -f k8s/namespace.yaml
    openssl req -x509 -newkey rsa:2048 -nodes -days 365 -keyout tls.key -out tls.crt \
      -subj "/CN=wisecow.local" -addext "subjectAltName=DNS:localhost,IP:127.0.0.1"
    kubectl -n wisecow create secret tls wisecow-tls --cert=tls.crt --key=tls.key
    kubectl apply -f k8s/
    kubectl -n wisecow port-forward svc/wisecow 8443:443
    curl --cacert tls.crt https://localhost:8443

The certificate is self-signed, for demonstration. In production, fill the
`wisecow-tls` secret from cert-manager or another trusted CA.

## CI/CD

A push to `main` lints the scripts, builds the image, pushes it to GHCR, deploys
it and smoke-tests it over HTTPS.

* Without a `KUBECONFIG` secret, it deploys to a temporary kind cluster on the
  runner. This checks the deployment but does not keep it running.
* For continuous deployment to your own cluster, add a `KUBECONFIG` repository
  secret (`base64 -w0 < kubeconfig`). The API server must be reachable from
  GitHub, and the GHCR package must be public (or add an image pull secret).

## Scripts (Problem Statement 2)

    ./scripts/system_health.sh
    CPU_MAX=90 LOG_FILE=/tmp/health.log ./scripts/system_health.sh
    python3 scripts/app_health_checker.py https://example.com
    python3 scripts/app_health_checker.py https://localhost:8443 --cacert tls.crt --interval 30
