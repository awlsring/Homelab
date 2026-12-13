// Jest 26 does not resolve the node: imports used by cdk8s YAML.
jest.mock("node:buffer", () => require("buffer"), { virtual: true });

jest.mock("node:process", () => process, { virtual: true });

import { Testing } from "cdk8s";
import { OpenCloudChart } from "./opencloud";
import { getMachineFromInventory } from "../../config/configuration";
import { readFileSync } from "fs";
import { resolve } from "path";

test("the private drive routes only to the NAS filter and uses managed TLS", () => {
  const address = getMachineFromInventory("phyrexia").ipv4;
  const chart = new OpenCloudChart(Testing.app(), address);
  const resources = Testing.synth(chart);
  const byKind = (kind: string) => resources.find(r => r.kind === kind);
  expect(resources.map(r => r.kind).sort()).toEqual([
    "EndpointSlice", "Ingress", "Namespace", "Service",
  ]);
  const service = byKind("Service");
  const slice = byKind("EndpointSlice");
  const ingress = byKind("Ingress");
  const spec = resolve(__dirname, "../../../resources/opencloud/app.json");
  const services = JSON.parse(readFileSync(spec, "utf8")).custom_compose_config.services;
  expect(service.spec.selector).toBeUndefined();
  expect(service.spec.type).toBe("ClusterIP");
  expect(slice.metadata.labels["kubernetes.io/service-name"]).toBe(service.metadata.name);
  expect(slice.endpoints).toEqual([{ addresses: [address], conditions: { ready: true } }]);
  const { port, name } = service.spec.ports[0];
  expect(slice.ports).toEqual([{ name, port, protocol: "TCP" }]);
  expect(services["ingress-filter"].ports).toEqual([address + ":" + port + ":" + port]);
  expect(services.opencloud).not.toHaveProperty("ports");
  const host = new URL(services.opencloud.environment.OC_URL).hostname;
  expect(ingress.spec.rules[0].host).toBe(host);
  expect(ingress.spec.rules[0].http.paths[0].backend.service).toEqual({
    name: service.metadata.name, port: { number: port },
  });
  expect(ingress.metadata.annotations["cert-manager.io/cluster-issuer"]).toBe("prod");
  expect(ingress.spec.tls).toEqual([{ hosts: [host], secretName: "opencloud-tls" }]);
});
