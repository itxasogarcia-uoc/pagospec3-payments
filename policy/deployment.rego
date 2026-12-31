package main

import rego.v1

containers contains c if {
	input.kind == "Deployment"
	some c in input.spec.template.spec.containers
}

deny contains msg if {
	some c in containers
	not c.securityContext.runAsNonRoot
	msg := sprintf("%s: debe declarar runAsNonRoot: true", [c.name])
}

deny contains msg if {
	some c in containers
	not c.securityContext.allowPrivilegeEscalation == false
	msg := sprintf("%s: debe impedir la escalada de privilegios", [c.name])
}

deny contains msg if {
	some c in containers
	not startswith(c.image, "ghcr.io/pagospec3/")
	msg := sprintf("%s: la imagen no viene del registro aprobado", [c.name])
}

deny contains msg if {
	some c in containers
	endswith(c.image, ":latest")
	msg := sprintf("%s: prohibido usar la etiqueta latest", [c.name])
}

deny contains msg if {
	some c in containers
	not c.resources.limits.memory
	msg := sprintf("%s: falta el limite de memoria", [c.name])
}
