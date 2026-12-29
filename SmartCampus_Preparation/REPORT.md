# SmartCampus: answers, commands and results

All commands run from `SmartCampus_Preparation/`. Outputs are copied from a test run and shortened where marked `...`.

## Part I: Docker and Docker Compose

### Q1. Dockerfile

| Problem | Correction |
|---|---|
| `python:3.12` is large | `python:3.12-slim` |
| `COPY . .` before `pip install` breaks the cache on every code change | Copy `requirements.txt`, install, then copy `app.py` |
| pip keeps its download cache | `pip install --no-cache-dir` |
| `EXPOSE 8000`, but the app listens on 5000 | `EXPOSE 5000` |
| Runs as root | Dedicated user, `USER 10001` |
| Flask development server | Gunicorn: `gunicorn --bind 0.0.0.0:5000 --workers 2 app:app` |

### Q2. Build

```console
$ docker build -t ticket-service:1.0.0 .
$ docker images ticket-service
IMAGE                  ID             DISK USAGE   CONTENT SIZE
ticket-service:1.0.0   ...            207MB        50.7MB
$ docker run --rm --entrypoint id ticket-service:1.0.0
uid=10001(appuser) gid=10001(appuser) groups=10001(appuser)
```

### Q3. Docker Compose

| Problem | Correction |
|---|---|
| `8000:8000` targets a port nothing listens on | `8000:5000` |
| `DB_HOST: localhost` is the API container itself | `DB_HOST: db`, the service name resolved by Docker DNS |
| `depends_on` only waits for the container to start | `pg_isready` healthcheck and `condition: service_healthy` |
| No persistent storage | Named volume `db-data` |
| PostgreSQL published on 5432 | `ports` removed; reachable only on the Compose network |
| No restart policy | `restart: on-failure` |

```console
$ cp .env.example .env      # then set the lab password
$ docker compose up -d
$ docker compose ps
NAME                IMAGE                  SERVICE   STATUS                    PORTS
smartcampus-api-1   ticket-service:1.0.0   api       Up 6 seconds              0.0.0.0:8000->5000/tcp
smartcampus-db-1    postgres:16-alpine     db        Up 12 seconds (healthy)   5432/tcp
```

`5432/tcp` with no host address means the port is not published.

### Q4. Tests and persistence

```console
$ curl -i http://localhost:8000/health
HTTP/1.1 200 OK
{"status":"ok"}

$ curl -i -X POST http://localhost:8000/tickets -H "Content-Type: application/json" \
    -d '{"student_id":101,"title":"Wi-Fi connection problem"}'
HTTP/1.1 201 CREATED
{"id":1,"status":"OPEN","student_id":101,"title":"Wi-Fi connection problem"}

$ docker compose down
$ docker compose up -d
$ curl http://localhost:8000/tickets
[{"id":1,"status":"OPEN","student_id":101,"title":"Wi-Fi connection problem"}]
```

**Why the data was preserved:** PostgreSQL writes to the named volume `db-data`, whose lifecycle is separate from the containers. `docker compose down` removes containers and the network but not named volumes. `docker compose down -v` would delete the data.

## Part II: Kubernetes

Default namespace for the commands below: `kubectl config set-context --current --namespace=exam`

### Q5. Deployment

Completed with `replicas: 2`, selector `app: ticket` (must match the Pod label), image `ticket-service:1.0.0`, `containerPort: 5000` and an HTTP readiness probe on `/health`.

```console
$ docker image save --platform linux/amd64 -o v1.tar ticket-service:1.0.0
$ kind load image-archive v1.tar --name exam
$ kubectl apply -f k8s/deployment.yaml
$ kubectl get pods -l app=ticket
NAME                   READY   STATUS    RESTARTS   AGE
api-5b5d6665bd-46zcb   1/1     Running   0          7s
api-5b5d6665bd-wjghx   1/1     Running   0          7s
```

### Q6. Service

1. `selector: app: student` matches no Pod, so the Service has no endpoints. Corrected to `app: ticket`.
2. `targetPort: 8000` is not the container port. Corrected to `5000`.

```console
$ kubectl apply -f k8s/service.yaml
$ kubectl get endpointslices -l kubernetes.io/service-name=api
NAME        ADDRESSTYPE   PORTS   ENDPOINTS               AGE
api-ljvx2   IPv4          5000    10.244.0.9,10.244.0.8   0s

$ kubectl port-forward service/api 8001:5000      # separate terminal
$ curl -i http://localhost:8001/health
HTTP/1.1 200 OK
{"status":"ok"}
```

### Q7. Scaling and self-healing

```console
$ kubectl scale deployment/api --replicas=3
$ kubectl delete pod api-5b5d6665bd-46zcb
$ kubectl get pods -l app=ticket
NAME                   READY   STATUS    RESTARTS   AGE
api-5b5d6665bd-7dsg9   0/1     Running   0          1s
api-5b5d6665bd-vkv76   1/1     Running   0          8s
api-5b5d6665bd-wjghx   1/1     Running   0          21s
```

**Why a new Pod appears:** the Deployment declares a desired state of 3 replicas, enforced by its ReplicaSet. After the deletion the ReplicaSet controller sees 2 Pods instead of 3 and creates a replacement. It is a new Pod with a new name, not the old one restarted.

### Q8. Rolling update and rollback

```console
$ kubectl set image deployment/api ticket=ticket-service:2.0.0
$ kubectl rollout status deployment/api
deployment "api" successfully rolled out
$ kubectl rollout history deployment/api
REVISION  CHANGE-CAUSE
1         <none>
2         <none>

$ kubectl rollout undo deployment/api
$ kubectl rollout status deployment/api
deployment "api" successfully rolled out
$ kubectl get deployment api -o jsonpath='{.spec.template.spec.containers[0].image}'
ticket-service:1.0.0
```

After the rollback the history shows revisions 2 and 3: revision 1 was reused as revision 3.

### Q9. API Gateway

`proxy_pass http://student:5000/;` names a Service that does not exist. Corrected to `http://api:5000/`. The trailing slash replaces the `/api/` prefix, so `/api/tickets` reaches the service as `/tickets`.

```console
$ kubectl apply -f k8s/gateway-config.yaml
$ kubectl rollout restart deployment/gateway
$ kubectl rollout status deployment/gateway
$ kubectl port-forward service/gateway 8080:80    # separate terminal

$ curl -s -o /dev/null -w '%{http_code}\n' http://localhost:8080/api/tickets
$ curl -s -o /dev/null -w '%{http_code}\n' -H "X-API-Key: wrong-key" http://localhost:8080/api/tickets
$ curl -s -o /dev/null -w '%{http_code}\n' -H "X-API-Key: campus-key" http://localhost:8080/api/tickets
```

| Request | HTTP status |
|---|---|
| Without API key | 401 |
| With an incorrect API key | 401 |
| With the correct API key | 200 |

The last request returns `[]` because the Kubernetes database is independent of the Compose database.

**Why a gateway is useful:** it gives clients a single entry point and hides the internal services. Cross-cutting concerns such as authentication, routing, rate limiting, TLS and logging are handled once instead of in every service, and services can move or scale without clients changing.
