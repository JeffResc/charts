{{/*
Expand the name of the chart.
*/}}
{{- define "wardrowbe.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
*/}}
{{- define "wardrowbe.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 50 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 50 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 50 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "wardrowbe.labels" -}}
helm.sh/chart: {{ printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{ include "wardrowbe.selectorLabels" . }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "wardrowbe.selectorLabels" -}}
app.kubernetes.io/name: {{ include "wardrowbe.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Name of the service account to use
*/}}
{{- define "wardrowbe.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "wardrowbe.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
An environment variable from a secret. Uses the existing secret when set, else the chart secret
when a value is set, else renders nothing.
Arguments: root, name, existingSecret, existingKey, value, key
*/}}
{{- define "wardrowbe.secretEnv" -}}
{{- if or .existingSecret .value }}
- name: {{ .name }}
  valueFrom:
    secretKeyRef:
      name: {{ .existingSecret | default (include "wardrowbe.fullname" .root) }}
      key: {{ ternary .existingKey .key (not (empty .existingSecret)) }}
{{- end }}
{{- end }}

{{/*
DATABASE_URL and REDIS_URL
*/}}
{{- define "wardrowbe.datastoreEnv" -}}
{{- if and (not .Values.postgresql.enabled) .Values.externalDatabase.urlKey }}
- name: DATABASE_URL
  valueFrom:
    secretKeyRef:
      name: {{ required "externalDatabase.existingSecret is required with externalDatabase.urlKey" .Values.externalDatabase.existingSecret }}
      key: {{ .Values.externalDatabase.urlKey }}
{{- else if .Values.postgresql.enabled }}
- name: DATABASE_PASSWORD
  valueFrom:
    secretKeyRef:
      name: {{ include "postgres.secretName" .Subcharts.postgresql }}
      key: {{ include "postgres.adminPasswordKey" .Subcharts.postgresql }}
- name: DATABASE_URL
  value: {{ printf "postgresql+asyncpg://%s:$(DATABASE_PASSWORD)@%s:%v/%s" .Values.postgresql.auth.username (include "postgres.fullname" .Subcharts.postgresql) .Values.postgresql.service.port .Values.postgresql.auth.database | quote }}
{{- else }}
{{- with .Values.externalDatabase }}
- name: DATABASE_PASSWORD
  valueFrom:
    secretKeyRef:
      name: {{ .existingSecret | default (include "wardrowbe.fullname" $) }}
      key: {{ ternary .passwordKey "database-password" (not (empty .existingSecret)) }}
- name: DATABASE_URL
  value: {{ printf "postgresql+asyncpg://%s:$(DATABASE_PASSWORD)@%s:%v/%s" .username (required "externalDatabase.host is required when postgresql.enabled is false" .host) .port .database | quote }}
{{- end }}
{{- end }}
{{- if .Values.externalValkey.existingSecret }}
- name: REDIS_URL
  valueFrom:
    secretKeyRef:
      name: {{ .Values.externalValkey.existingSecret }}
      key: {{ .Values.externalValkey.urlKey }}
{{- else if .Values.externalValkey.url }}
- name: REDIS_URL
  value: {{ .Values.externalValkey.url | quote }}
{{- else if .Values.valkey.enabled }}
{{- if .Values.valkey.auth.enabled }}
{{- fail "with valkey.auth.enabled, set externalValkey.existingSecret to a secret with the authenticated URL" }}
{{- end }}
- name: REDIS_URL
  value: {{ printf "redis://%s:%v/0" (include "valkey.fullname" .Subcharts.valkey) .Values.valkey.service.port | quote }}
{{- else }}
{{- fail "set externalValkey.url or externalValkey.existingSecret when valkey.enabled is false" }}
{{- end }}
{{- end }}

{{/*
Environment of the backend and workers
*/}}
{{- define "wardrowbe.backendEnv" -}}
{{- include "wardrowbe.datastoreEnv" . }}
- name: SECRET_KEY
  valueFrom:
    secretKeyRef:
      name: {{ .Values.secrets.existingSecret | default (include "wardrowbe.fullname" .) }}
      key: {{ ternary .Values.secrets.secretKeyKey "secret-key" (not (empty .Values.secrets.existingSecret)) }}
{{- with .Values.auth.oidc }}
{{- include "wardrowbe.secretEnv" (dict "root" $ "name" "OIDC_CLIENT_ID" "existingSecret" .existingSecret "existingKey" .clientIdKey "value" .clientId "key" "oidc-client-id") }}
{{- include "wardrowbe.secretEnv" (dict "root" $ "name" "OIDC_CLIENT_SECRET" "existingSecret" .existingSecret "existingKey" .clientSecretKey "value" .clientSecret "key" "oidc-client-secret") }}
{{- end }}
{{- with .Values.auth.forwardAuth }}
{{- include "wardrowbe.secretEnv" (dict "root" $ "name" "FORWARD_AUTH_SECRET" "existingSecret" .existingSecret "existingKey" .secretKey "value" .secret "key" "forward-auth-secret") }}
{{- end }}
{{- with .Values.ai }}
{{- include "wardrowbe.secretEnv" (dict "root" $ "name" "AI_API_KEY" "existingSecret" .existingSecret "existingKey" .apiKeyKey "value" .apiKey "key" "ai-api-key") }}
{{- end }}
{{- with .Values.notifications.ntfy }}
{{- include "wardrowbe.secretEnv" (dict "root" $ "name" "NTFY_TOKEN" "existingSecret" .existingSecret "existingKey" .tokenKey "value" .token "key" "ntfy-token") }}
{{- end }}
{{- with .Values.notifications.smtp }}
{{- include "wardrowbe.secretEnv" (dict "root" $ "name" "SMTP_USER" "existingSecret" .existingSecret "existingKey" .userKey "value" .user "key" "smtp-user") }}
{{- include "wardrowbe.secretEnv" (dict "root" $ "name" "SMTP_PASSWORD" "existingSecret" .existingSecret "existingKey" .passwordKey "value" .password "key" "smtp-password") }}
{{- end }}
{{- end }}

{{/*
Environment of the frontend
*/}}
{{- define "wardrowbe.frontendEnv" -}}
- name: NEXTAUTH_URL
  value: {{ .Values.appUrl | quote }}
- name: BACKEND_URL
  value: {{ printf "http://%s-backend:%v" (include "wardrowbe.fullname" .) .Values.backend.service.port | quote }}
- name: NEXTAUTH_SECRET
  valueFrom:
    secretKeyRef:
      name: {{ .Values.secrets.existingSecret | default (include "wardrowbe.fullname" .) }}
      key: {{ ternary .Values.secrets.nextauthSecretKey "nextauth-secret" (not (empty .Values.secrets.existingSecret)) }}
{{- if .Values.auth.devMode }}
- name: DEV_MODE
  value: "true"
{{- end }}
{{- with .Values.auth.oidc }}
{{- with .issuerUrl }}
- name: OIDC_ISSUER_URL
  value: {{ . | quote }}
{{- end }}
{{- with .endSessionUrl }}
- name: OIDC_END_SESSION_URL
  value: {{ . | quote }}
{{- end }}
{{- include "wardrowbe.secretEnv" (dict "root" $ "name" "OIDC_CLIENT_ID" "existingSecret" .existingSecret "existingKey" .clientIdKey "value" .clientId "key" "oidc-client-id") }}
{{- include "wardrowbe.secretEnv" (dict "root" $ "name" "OIDC_CLIENT_SECRET" "existingSecret" .existingSecret "existingKey" .clientSecretKey "value" .clientSecret "key" "oidc-client-secret") }}
{{- end }}
{{- with .Values.auth.forwardAuth }}
{{- include "wardrowbe.secretEnv" (dict "root" $ "name" "FORWARD_AUTH_SECRET" "existingSecret" .existingSecret "existingKey" .secretKey "value" .secret "key" "forward-auth-secret") }}
{{- with .logoutUrl }}
- name: FORWARD_AUTH_LOGOUT_URL
  value: {{ . | quote }}
{{- end }}
{{- with .tinyauthUrl }}
- name: TINYAUTH_URL
  value: {{ . | quote }}
{{- end }}
{{- end }}
{{- end }}

{{/*
A Deployment for one component.
Arguments: root, component, values, image (backend|frontend), env, command, port, uploads
*/}}
{{- define "wardrowbe.deployment" -}}
{{- $root := .root }}
{{- $v := .values }}
{{- $image := printf "%s:%s-%s" $root.Values.image.repository .image ($root.Values.image.tag | default $root.Chart.AppVersion) }}
{{- $uploads := and .uploads $root.Values.persistence.enabled }}
{{- $colocate := and $uploads (not (has "ReadWriteMany" $root.Values.persistence.accessModes)) }}
{{- $affinity := deepCopy $v.affinity }}
{{- if $colocate }}
{{- $term := dict "topologyKey" "kubernetes.io/hostname" "labelSelector" (dict "matchLabels" (dict "app.kubernetes.io/instance" $root.Release.Name "wardrowbe/uploads" "true")) }}
{{- $podAffinity := $affinity.podAffinity | default dict }}
{{- $_ := set $podAffinity "requiredDuringSchedulingIgnoredDuringExecution" (append ($podAffinity.requiredDuringSchedulingIgnoredDuringExecution | default list) $term) }}
{{- $_ := set $affinity "podAffinity" $podAffinity }}
{{- end }}
apiVersion: apps/v1
kind: Deployment
metadata:
  name: {{ include "wardrowbe.fullname" $root }}-{{ .component }}
  labels:
    {{- include "wardrowbe.labels" $root | nindent 4 }}
    app.kubernetes.io/component: {{ .component }}
spec:
  replicas: {{ $v.replicaCount }}
  {{- with $v.strategy }}
  strategy:
    {{- toYaml . | nindent 4 }}
  {{- end }}
  selector:
    matchLabels:
      {{- include "wardrowbe.selectorLabels" $root | nindent 6 }}
      app.kubernetes.io/component: {{ .component }}
  template:
    metadata:
      annotations:
        checksum/config: {{ include (print $root.Template.BasePath "/configmap.yaml") $root | sha256sum }}
        checksum/secrets: {{ list $root.Values.auth $root.Values.secrets $root.Values.ai $root.Values.notifications $root.Values.externalDatabase | toJson | sha256sum }}
        {{- with $v.podAnnotations }}
        {{- toYaml . | nindent 8 }}
        {{- end }}
      labels:
        {{- include "wardrowbe.labels" $root | nindent 8 }}
        app.kubernetes.io/component: {{ .component }}
        {{- if $uploads }}
        wardrowbe/uploads: "true"
        {{- end }}
        {{- with $v.podLabels }}
        {{- toYaml . | nindent 8 }}
        {{- end }}
    spec:
      {{- with $root.Values.imagePullSecrets }}
      imagePullSecrets:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      serviceAccountName: {{ include "wardrowbe.serviceAccountName" $root }}
      automountServiceAccountToken: {{ $root.Values.serviceAccount.automount }}
      enableServiceLinks: false
      {{- with $v.podSecurityContext }}
      securityContext:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      {{- if and (eq .component "backend") $root.Values.migrations.enabled }}
      initContainers:
        - name: migrations
          image: {{ $image | quote }}
          imagePullPolicy: {{ $root.Values.image.pullPolicy }}
          command: ["alembic", "upgrade", "head"]
          securityContext:
            {{- toYaml $v.securityContext | nindent 12 }}
          envFrom:
            - configMapRef:
                name: {{ include "wardrowbe.fullname" $root }}
            {{- with $root.Values.extraEnvFrom }}
            {{- toYaml . | nindent 12 }}
            {{- end }}
          env:
            {{- .env | nindent 12 }}
            {{- with concat $root.Values.extraEnv $v.extraEnv }}
            {{- toYaml . | nindent 12 }}
            {{- end }}
          {{- with $v.extraVolumeMounts }}
          volumeMounts:
            {{- toYaml . | nindent 12 }}
          {{- end }}
          resources:
            {{- toYaml $v.resources | nindent 12 }}
      {{- end }}
      containers:
        - name: {{ .component }}
          image: {{ $image | quote }}
          imagePullPolicy: {{ $root.Values.image.pullPolicy }}
          {{- with .command }}
          command:
            {{- toYaml . | nindent 12 }}
          {{- end }}
          securityContext:
            {{- toYaml $v.securityContext | nindent 12 }}
          {{- if or (eq .image "backend") $root.Values.extraEnvFrom }}
          envFrom:
            {{- if eq .image "backend" }}
            - configMapRef:
                name: {{ include "wardrowbe.fullname" $root }}
            {{- end }}
            {{- with $root.Values.extraEnvFrom }}
            {{- toYaml . | nindent 12 }}
            {{- end }}
          {{- end }}
          env:
            {{- .env | nindent 12 }}
            {{- with concat $root.Values.extraEnv $v.extraEnv }}
            {{- toYaml . | nindent 12 }}
            {{- end }}
          {{- with .port }}
          ports:
            - name: http
              containerPort: {{ . }}
              protocol: TCP
          {{- end }}
          {{- with $v.livenessProbe }}
          livenessProbe:
            {{- toYaml . | nindent 12 }}
          {{- end }}
          {{- with $v.readinessProbe }}
          readinessProbe:
            {{- toYaml . | nindent 12 }}
          {{- end }}
          resources:
            {{- toYaml $v.resources | nindent 12 }}
          {{- if or .uploads $v.extraVolumeMounts }}
          volumeMounts:
            {{- if .uploads }}
            - name: uploads
              mountPath: /data/uploads
            {{- end }}
            {{- with $v.extraVolumeMounts }}
            {{- toYaml . | nindent 12 }}
            {{- end }}
          {{- end }}
      {{- if or .uploads $v.extraVolumes }}
      volumes:
        {{- if .uploads }}
        - name: uploads
          {{- if $uploads }}
          persistentVolumeClaim:
            claimName: {{ $root.Values.persistence.existingClaim | default (printf "%s-uploads" (include "wardrowbe.fullname" $root)) }}
          {{- else }}
          emptyDir: {}
          {{- end }}
        {{- end }}
        {{- with $v.extraVolumes }}
        {{- toYaml . | nindent 8 }}
        {{- end }}
      {{- end }}
      {{- with $v.nodeSelector }}
      nodeSelector:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      {{- with $affinity }}
      affinity:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      {{- with $v.tolerations }}
      tolerations:
        {{- toYaml . | nindent 8 }}
      {{- end }}
{{- end }}
