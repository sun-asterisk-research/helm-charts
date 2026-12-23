{{/*
Render a Gateway API HTTPRoute to a Service of the chart.

Values (under Scope):
  httpRoute.parentRefs   Gateways (or listeners) the route attaches to. Required.
  httpRoute.hostnames    Hostnames the route serves; empty serves every
                         hostname the parent listeners accept.
  httpRoute.matches      Matches of the main rule; overrides Args.matches.
  httpRoute.filters      Filters of the main rule; appended to Args.filters.
  httpRoute.extraRules   Further rules, rendered as given.
  httpRoute.labels, httpRoute.annotations

Args:
  name / nameTemplate    Route name, as in tplchart.renderName.
  component, labels, annotations
  service                Backend: name / nameTemplate and port. The port must
                         be the Service port number: HTTPRoute backends do
                         not accept port names.
  matches                Default matches of the main rule; without any, the
                         rule matches every path (PathPrefix /).
  filters                Filters of the main rule.

TLS terminates on the Gateway listener, so the route carries no TLS settings.

{{ include "tplchart.httpRoute" (dict
  "context" .
  "Args" (dict "service" (dict "nameTemplate" "%s" "port" 80))
) }}
*/}}
{{- define "tplchart.httpRoute" }}
{{- $Values := include "tplchart.utils.scopedValues" . | fromYaml }}
{{- $Args := .Args | default dict }}
{{- $route := $Values.httpRoute | default dict }}
{{- $svcName := include "tplchart.renderName" (dict "name" $Args.service.name "nameTemplate" $Args.service.nameTemplate "context" .context) }}
{{- $port := $Args.service.port }}
{{- if not (or (kindIs "int" $port) (kindIs "int64" $port) (kindIs "float64" $port)) }}
{{- fail (printf "tplchart.httpRoute: service.port must be a port number, got %v" $port) }}
{{- end }}
{{- if empty $route.parentRefs }}
{{- fail "tplchart.httpRoute: httpRoute.parentRefs is required" }}
{{- end }}
{{- $matches := $route.matches | default $Args.matches | default (list (dict "path" (dict "type" "PathPrefix" "value" "/"))) }}
{{- $filters := concat ($Args.filters | default list) ($route.filters | default list) }}
---
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: {{ (include "tplchart.renderName" (dict "name" $Args.name "nameTemplate" $Args.nameTemplate "context" .context)) }}
  namespace: {{ include "common.names.namespace" .context | quote }}
  labels:
    {{- include "tplchart.labels" (dict "customLabels" (list $Args.labels $route.labels .context.Values.commonLabels) "component" $Args.component "context" .context) | nindent 4 }}
  {{- if or $Args.annotations $route.annotations .context.Values.commonAnnotations }}
  annotations:
    {{- include "tplchart.utils.renderDicts" (dict "values" (list $Args.annotations $route.annotations .context.Values.commonAnnotations) "context" .context) | nindent 4 -}}
  {{- end }}
spec:
  parentRefs:
    {{- include "common.tplvalues.render" (dict "value" $route.parentRefs "context" .context) | nindent 4 }}
  {{- if $route.hostnames }}
  hostnames:
    {{- range $route.hostnames }}
    - {{ include "common.tplvalues.render" (dict "value" . "context" $.context) | quote }}
    {{- end }}
  {{- end }}
  rules:
    - matches:
        {{- include "common.tplvalues.render" (dict "value" $matches "context" .context) | nindent 8 }}
      {{- if $filters }}
      filters:
        {{- include "common.tplvalues.render" (dict "value" $filters "context" .context) | nindent 8 }}
      {{- end }}
      backendRefs:
        - name: {{ $svcName }}
          port: {{ $port | int }}
    {{- if $route.extraRules }}
    {{- include "common.tplvalues.render" (dict "value" $route.extraRules "context" .context) | nindent 4 }}
    {{- end }}
{{- end -}}
