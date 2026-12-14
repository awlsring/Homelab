# Import DB into CloudNativePG

Importing an external database into CloudNativePG requires adding an import section under the `initdb` portion on the cluster bootstrap options

Use the following example with your own source host and credentials.

```yaml
apiVersion: postgresql.cnpg.io/v1
kind: Cluster
metadata:
  name: example-db
  namespace: example
spec:
  bootstrap:
    initdb:
      database: app
      owner: app
      secret:
        name: example-db-credentials
      import:
        type: microservice
        databases:
          - app
        source:
          externalCluster: cluster-pg96
  externalClusters:
    - name: cluster-pg96
      connectionParameters:
        host: 192.0.2.10
        user: app
        dbname: app
      password:
        name: example-db-credentials
        key: password
  instances: 1
  primaryUpdateStrategy: unsupervised
  storage:
    size: 5Gi
    storageClass: local-path
```

This will import from the database at 192.0.2.10 using the user and dbname specified under external cluster. When done, the `import` section can be deleted from the cluster spec.

## References

- https://cloudnative-pg.io/documentation/1.25/database_import/
