{{- define "demandportal.fullname" -}}
demandportal-{{ .Values.environment }}
{{- end -}}

{{- define "demandportal.labels" -}}
app.kubernetes.io/name: demandportal
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/environment: {{ .Values.environment }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end -}}
