import { ApiObject, JsonPatch } from "cdk8s";
import { Service } from "cdk8s-plus-31";
import { Construct } from "constructs";
import { KubeEndpointSlice, KubeIngress } from "../../imports/k8s";
import { HomelabChart } from "../../constructs/charts/homelab-chart";
import { CERT_ISSUER_NAME_PROD } from "../../constructs/cert-manager/issuers";

export class OpenCloudChart extends HomelabChart {
  constructor(scope: Construct, address: string) {
    super(scope, "opencloud", { namespace: "opencloud" });

    // The NAS owns the workload. Route only to its filtered host port.
    const port = 30259;
    const service = new Service(this, "backend", {
      metadata: { name: "opencloud" },
      ports: [{ name: "web", port, targetPort: port }],
    });
    ApiObject.of(service).addJsonPatch(JsonPatch.remove("/spec/selector"));
    new KubeEndpointSlice(this, "phyrexia", {
      metadata: {
        labels: {
          "kubernetes.io/service-name": service.name,
          "endpointslice.kubernetes.io/managed-by": "homelab-cdk8s",
        },
      },
      addressType: "IPv4",
      endpoints: [{ addresses: [address], conditions: { ready: true } }],
      ports: [{ name: "web", port, protocol: "TCP" }],
    });
    const host = "drive.us-drig-1.drigs.org";
    // cert-manager creates and owns the TLS Secret.
    new KubeIngress(this, "drive", {
      metadata: {
        annotations: {
          "cert-manager.io/cluster-issuer": CERT_ISSUER_NAME_PROD,
          "nginx.ingress.kubernetes.io/proxy-body-size": "10g",
          "nginx.ingress.kubernetes.io/proxy-request-buffering": "off",
          "nginx.ingress.kubernetes.io/proxy-read-timeout": "3600",
          "nginx.ingress.kubernetes.io/proxy-send-timeout": "3600",
        },
      },
      spec: {
        ingressClassName: "nginx",
        rules: [{
          host,
          http: {
            paths: [{
              path: "/",
              pathType: "Prefix",
              backend: { service: { name: service.name, port: { number: port } } },
            }],
          },
        }],
        tls: [{ hosts: [host], secretName: "opencloud-tls" }],
      },
    });
  }
}
