# wardrowbe

> For the latest released documentation, parameters, and changelog, visit [charts.jeffresc.dev](https://charts.jeffresc.dev).

Helm chart for deploying [Wardrowbe](https://github.com/Anyesh/wardrowbe).

This chart is not maintained by the upstream project and any issues with the chart should be raised [here](https://github.com/JeffResc/charts/issues/new).

## Source code

- https://github.com/Anyesh/wardrowbe

## TL;DR

### Using Helm Repository
```
helm repo add jeffresc https://charts.jeffresc.dev
helm repo update
helm install wardrowbe jeffresc/wardrowbe
```

### Using OCI Registry (GHCR)
```
helm install wardrowbe oci://ghcr.io/jeffresc/charts/wardrowbe
```

## Uninstalling the Chart
```
helm uninstall wardrowbe
```

The uploads claim and the PostgreSQL volume stay after uninstall.
The generated database password does not stay. To reinstall on the same volume, set `postgresql.auth.password` or `postgresql.auth.existingSecret` before the first install.

## Example values

```yaml
appUrl: https://wardrobe.example.com
auth:
  oidc:
    issuerUrl: https://auth.example.com
    clientId: wardrowbe
    clientSecret: change-me
ai:
  baseUrl: http://ollama.ollama.svc:11434/v1
  visionModel: llava:7b
  textModel: gemma3
config:
  AI_TIMEOUT: "300"
```

## Routing with Istio

The Ingress is disabled by default. This VirtualService does the same routing for a release named `wardrowbe`:

```yaml
apiVersion: networking.istio.io/v1
kind: VirtualService
metadata:
  name: wardrowbe
spec:
  hosts:
    - wardrobe.example.com
  gateways:
    - istio-system/gateway
  http:
    - match:
        - uri:
            prefix: /api/v1/
      route:
        - destination:
            host: wardrowbe-backend
            port:
              number: 8000
    - route:
        - destination:
            host: wardrowbe-frontend
            port:
              number: 3000
```

AI requests can take minutes. Do not set a short `timeout` on the API route.

## External PostgreSQL and Valkey

```yaml
postgresql:
  enabled: false
externalDatabase:
  host: postgres.example.com
  existingSecret: wardrowbe-db   # key: postgres-password
valkey:
  enabled: false
externalValkey:
  url: redis://valkey.example.com:6379/0
```

## Notes

- **GitOps**: tools that render with `helm template` (Argo CD, for example) cannot read back generated secrets, so they change on every sync. Set `secrets.existingSecret` and `postgresql.auth.existingSecret`.
- **Upgrades**: the backend migrates the database when it starts. Back up the database before you upgrade, because a downgrade can lose data.
- **Storage**: with a `ReadWriteOnce` volume, the backend and workers run on the same node.

## Requirements

| Repository | Name | Version |
|------------|------|---------|
| https://valkey.io/valkey-helm/ | valkey | 1.1.1 |
| oci://registry-1.docker.io/cloudpirates | postgresql(postgres) | 0.24.2 |

## Values

| Key | Type | Default | Description |
|-----|------|---------|-------------|
| ai.apiKey | string | `""` | API key |
| ai.apiKeyKey | string | `"ai-api-key"` | Key of the API key in `existingSecret` |
| ai.baseUrl | string | `"https://api.openai.com/v1"` | OpenAI-compatible API base URL (OpenAI, Ollama, LocalAI, ...) |
| ai.enabled | bool | `true` | Set to false to run without internal AI |
| ai.existingSecret | string | `""` | Existing secret with the API key. Replaces `apiKey`. |
| ai.textModel | string | `"gpt-4o"` | Text model, comma-separated for rotation |
| ai.visionModel | string | `"gpt-4o"` | Vision model, comma-separated for rotation |
| appUrl | string | `"http://localhost:3000"` | Public URL of the application, without a trailing slash |
| auth.devMode | bool | `false` | Passwordless development login. Ignored by the backend when OIDC or forward-auth is set. Never use it on an exposed instance. |
| auth.forwardAuth.existingSecret | string | `""` | Existing secret with the shared secret. Replaces `secret`. |
| auth.forwardAuth.logoutUrl | string | `""` | Logout URL of your auth proxy |
| auth.forwardAuth.secret | string | `""` | Shared secret that your auth proxy sends as `X-Forward-Auth-Secret` (at least 32 characters) |
| auth.forwardAuth.secretKey | string | `"forward-auth-secret"` | Key of the shared secret in `existingSecret` |
| auth.forwardAuth.tinyauthUrl | string | `""` | TinyAuth URL, when TinyAuth is the auth proxy |
| auth.oidc.clientId | string | `""` | OIDC client ID |
| auth.oidc.clientIdKey | string | `"oidc-client-id"` | Key of the client ID in `existingSecret` |
| auth.oidc.clientSecret | string | `""` | OIDC client secret |
| auth.oidc.clientSecretKey | string | `"oidc-client-secret"` | Key of the client secret in `existingSecret` |
| auth.oidc.endSessionUrl | string | `""` | OIDC end session URL, used on logout |
| auth.oidc.existingSecret | string | `""` | Existing secret with the client ID and client secret. Replaces `clientId` and `clientSecret`. |
| auth.oidc.issuerUrl | string | `""` | OIDC issuer URL |
| auth.oidc.mobileClientId | string | `""` | Separate public client ID for the mobile app |
| backend.affinity | object | `{}` | Backend affinity |
| backend.extraEnv | list | `[]` | Extra environment variables for the backend |
| backend.extraVolumeMounts | list | `[]` | Extra volume mounts for the backend |
| backend.extraVolumes | list | `[]` | Extra volumes for the backend |
| backend.livenessProbe | object | `{"httpGet":{"path":"/api/v1/health","port":"http"},"initialDelaySeconds":30,"periodSeconds":30,"timeoutSeconds":10}` | Backend liveness probe |
| backend.nodeSelector | object | `{}` | Backend node selector |
| backend.podAnnotations | object | `{}` | Backend pod annotations |
| backend.podLabels | object | `{}` | Backend pod labels |
| backend.podSecurityContext | object | `{"fsGroup":1000}` | Backend pod security context |
| backend.readinessProbe | object | `{"httpGet":{"path":"/api/v1/health","port":"http"},"initialDelaySeconds":10,"periodSeconds":10,"timeoutSeconds":5}` | Backend readiness probe |
| backend.replicaCount | int | `1` | Number of backend replicas. Keep 1 while `migrations.enabled` is true. |
| backend.resources | object | `{}` | Backend resources |
| backend.securityContext | object | `{"allowPrivilegeEscalation":false,"capabilities":{"drop":["ALL"]},"runAsNonRoot":true,"runAsUser":1000,"seccompProfile":{"type":"RuntimeDefault"}}` | Backend container security context |
| backend.service.annotations | object | `{}` | Backend service annotations |
| backend.service.port | int | `8000` | Backend service port |
| backend.service.type | string | `"ClusterIP"` | Backend service type |
| backend.strategy | object | `{"type":"Recreate"}` | Deployment strategy. `Recreate` stops the old API before the migrations run. |
| backend.tolerations | list | `[]` | Backend tolerations |
| config | object | `{"LOG_LEVEL":"INFO","TRUSTED_PROXY_COUNT":"1"}` | Extra non-secret settings for the backend and workers, as environment variables. See the upstream `.env.example`. These override the values the chart sets. |
| externalDatabase.database | string | `"wardrowbe"` | Database name |
| externalDatabase.existingSecret | string | `""` | Existing secret with the password or the full URL |
| externalDatabase.host | string | `""` | Database host |
| externalDatabase.password | string | `""` | Database password. Use only URL-safe characters. |
| externalDatabase.passwordKey | string | `"postgres-password"` | Key of the password in `existingSecret` |
| externalDatabase.port | int | `5432` | Database port |
| externalDatabase.urlKey | string | `""` | Key in `existingSecret` with a full `postgresql+asyncpg://` URL. Replaces all other fields. |
| externalDatabase.username | string | `"wardrowbe"` | Database user |
| externalValkey.existingSecret | string | `""` | Existing secret with the URL, for servers with a password |
| externalValkey.url | string | `""` | URL such as `redis://host:6379/0` |
| externalValkey.urlKey | string | `"redis-url"` | Key of the URL in `existingSecret` |
| extraEnv | list | `[]` | Extra environment variables for all application containers |
| extraEnvFrom | list | `[]` | Extra `envFrom` sources for all application containers |
| frontend.affinity | object | `{}` | Frontend affinity |
| frontend.extraEnv | list | `[]` | Extra environment variables for the frontend |
| frontend.extraVolumeMounts | list | `[]` | Extra volume mounts for the frontend |
| frontend.extraVolumes | list | `[]` | Extra volumes for the frontend |
| frontend.livenessProbe | object | `{"httpGet":{"path":"/","port":"http"},"initialDelaySeconds":30,"periodSeconds":30,"timeoutSeconds":10}` | Frontend liveness probe |
| frontend.nodeSelector | object | `{}` | Frontend node selector |
| frontend.podAnnotations | object | `{}` | Frontend pod annotations |
| frontend.podLabels | object | `{}` | Frontend pod labels |
| frontend.podSecurityContext | object | `{}` | Frontend pod security context |
| frontend.readinessProbe | object | `{"httpGet":{"path":"/","port":"http"},"initialDelaySeconds":10,"periodSeconds":10,"timeoutSeconds":5}` | Frontend readiness probe |
| frontend.replicaCount | int | `1` | Number of frontend replicas |
| frontend.resources | object | `{}` | Frontend resources |
| frontend.securityContext | object | `{"allowPrivilegeEscalation":false,"capabilities":{"drop":["ALL"]},"runAsNonRoot":true,"runAsUser":1001,"seccompProfile":{"type":"RuntimeDefault"}}` | Frontend container security context |
| frontend.service.annotations | object | `{}` | Frontend service annotations |
| frontend.service.port | int | `3000` | Frontend service port |
| frontend.service.type | string | `"ClusterIP"` | Frontend service type |
| frontend.strategy | object | `{}` | Deployment strategy |
| frontend.tolerations | list | `[]` | Frontend tolerations |
| fullnameOverride | string | `""` | Full name override |
| image.pullPolicy | string | `"IfNotPresent"` | Image pull policy |
| image.repository | string | `"ghcr.io/anyesh/wardrowbe"` | Image repository. The backend and frontend are tags of the same repository. |
| image.tag | string | `""` | App version of the images, without the `backend-`/`frontend-` prefix. Defaults to the chart appVersion. |
| imagePullSecrets | list | `[]` | Docker registry pull secrets |
| imageWorker.affinity | object | `{}` | Image worker affinity |
| imageWorker.enabled | bool | `true` | Deploy the image worker. Without it, rotation and background removal jobs stay queued. |
| imageWorker.extraEnv | list | `[]` | Extra environment variables for the image worker |
| imageWorker.extraVolumeMounts | list | `[]` | Extra volume mounts for the image worker |
| imageWorker.extraVolumes | list | `[]` | Extra volumes for the image worker |
| imageWorker.nodeSelector | object | `{}` | Image worker node selector |
| imageWorker.podAnnotations | object | `{}` | Image worker pod annotations |
| imageWorker.podLabels | object | `{}` | Image worker pod labels |
| imageWorker.podSecurityContext | object | `{"fsGroup":1000}` | Image worker pod security context |
| imageWorker.replicaCount | int | `1` | Number of image worker replicas |
| imageWorker.resources | object | `{}` | Image worker resources. Upstream suggests a 1Gi memory limit for rembg. |
| imageWorker.securityContext | object | `{"allowPrivilegeEscalation":false,"capabilities":{"drop":["ALL"]},"runAsNonRoot":true,"runAsUser":1000,"seccompProfile":{"type":"RuntimeDefault"}}` | Image worker container security context |
| imageWorker.strategy | object | `{}` | Deployment strategy |
| imageWorker.tolerations | list | `[]` | Image worker tolerations |
| ingress.annotations | object | `{}` | Ingress annotations |
| ingress.className | string | `""` | IngressClass name |
| ingress.enabled | bool | `false` | Create an Ingress that routes `/api/v1` to the backend and `/` to the frontend |
| ingress.hosts | list | `[]` | Hostnames |
| ingress.tls | list | `[]` | TLS configuration |
| migrations.enabled | bool | `true` | Run `alembic upgrade head` in an init container of the backend |
| nameOverride | string | `""` | Name override |
| notifications.ntfy.existingSecret | string | `""` | Existing secret with the token. Replaces `token`. |
| notifications.ntfy.server | string | `""` | ntfy server URL |
| notifications.ntfy.token | string | `""` | ntfy access token |
| notifications.ntfy.tokenKey | string | `"ntfy-token"` | Key of the token in `existingSecret` |
| notifications.smtp.existingSecret | string | `""` | Existing secret with the username and password. Replaces `user` and `password`. |
| notifications.smtp.fromEmail | string | `""` | Sender address |
| notifications.smtp.fromName | string | `"Wardrowbe"` | Sender name |
| notifications.smtp.host | string | `""` | SMTP host |
| notifications.smtp.password | string | `""` | SMTP password |
| notifications.smtp.passwordKey | string | `"smtp-password"` | Key of the password in `existingSecret` |
| notifications.smtp.port | int | `587` | SMTP port |
| notifications.smtp.useTls | bool | `true` | Use TLS |
| notifications.smtp.user | string | `""` | SMTP username |
| notifications.smtp.userKey | string | `"smtp-user"` | Key of the username in `existingSecret` |
| persistence.accessModes | list | `["ReadWriteOnce"]` | Access modes. Without ReadWriteMany, the chart schedules all pods that mount the volume on one node. |
| persistence.annotations | object | `{"helm.sh/resource-policy":"keep"}` | PVC annotations. The default keeps your uploads on `helm uninstall`. |
| persistence.enabled | bool | `true` | Use a PersistentVolumeClaim. When false, uploads are lost on restart and not shared between pods. |
| persistence.existingClaim | string | `""` | Use an existing claim instead of creating one |
| persistence.size | string | `"10Gi"` | Size |
| persistence.storageClass | string | `""` | Storage class |
| postgresql.auth.database | string | `"wardrowbe"` | Database name |
| postgresql.auth.existingSecret | string | `""` | Existing secret with the password under `postgres-password` |
| postgresql.auth.password | string | `""` | Database password, generated when empty. Use only URL-safe characters. |
| postgresql.auth.username | string | `"wardrowbe"` | Database user |
| postgresql.enabled | bool | `true` | Deploy PostgreSQL. When false, set `externalDatabase`. |
| postgresql.image.tag | string | `"15"` | PostgreSQL version. Changing the major version needs a manual data migration. |
| secrets.existingSecret | string | `""` | Existing secret with both keys. Set this with GitOps tools, which cannot keep generated values. |
| secrets.nextauthSecret | string | `""` | NextAuth secret. Generated and kept across upgrades when empty. |
| secrets.nextauthSecretKey | string | `"nextauth-secret"` | Key of the NextAuth secret in `existingSecret` |
| secrets.secretKey | string | `""` | Key that signs backend tokens. Generated and kept across upgrades when empty. |
| secrets.secretKeyKey | string | `"secret-key"` | Key of the backend secret key in `existingSecret` |
| serviceAccount.annotations | object | `{}` | Annotations for the ServiceAccount |
| serviceAccount.automount | bool | `false` | Automatically mount the ServiceAccount's API credentials |
| serviceAccount.create | bool | `false` | Specifies whether a service account should be created |
| serviceAccount.name | string | `""` | Name of the ServiceAccount |
| valkey.enabled | bool | `true` | Deploy Valkey. When false, set `externalValkey`. |
| valkey.extraConfig | string | `"appendonly yes\n"` | Extra Valkey configuration |
| valkey.persistence.enabled | bool | `true` | Keep the job queue across restarts |
| valkey.persistence.size | string | `"1Gi"` | Valkey volume size |
| worker.affinity | object | `{}` | Worker affinity |
| worker.extraEnv | list | `[]` | Extra environment variables for the worker |
| worker.extraVolumeMounts | list | `[]` | Extra volume mounts for the worker |
| worker.extraVolumes | list | `[]` | Extra volumes for the worker |
| worker.nodeSelector | object | `{}` | Worker node selector |
| worker.podAnnotations | object | `{}` | Worker pod annotations |
| worker.podLabels | object | `{}` | Worker pod labels |
| worker.podSecurityContext | object | `{"fsGroup":1000}` | Worker pod security context |
| worker.replicaCount | int | `1` | Number of worker replicas |
| worker.resources | object | `{}` | Worker resources |
| worker.securityContext | object | `{"allowPrivilegeEscalation":false,"capabilities":{"drop":["ALL"]},"runAsNonRoot":true,"runAsUser":1000,"seccompProfile":{"type":"RuntimeDefault"}}` | Worker container security context |
| worker.strategy | object | `{}` | Deployment strategy |
| worker.tolerations | list | `[]` | Worker tolerations |

## Changelog

See [CHANGELOG.md](./CHANGELOG.md) for the full release history.
