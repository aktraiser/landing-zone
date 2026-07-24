# Bootstrap du backend Terraform

Ce module crée le coffre-fort du state Terraform. Il est le seul module autorisé
à démarrer temporairement avec le backend local implicite de Terraform.

## Ce que Terraform crée

```text
rg-alz-tfstate-dev-frc
└─ Storage Account dédié
   └─ conteneur privé tfstate
      └─ versions et soft delete activés
```

Le Storage Account utilise TLS 1.2, refuse les blobs publics et les Storage
Account keys, et désactive les utilisateurs locaux. Les accès aux données Blob
reposent sur Microsoft Entra ID et le rôle `Storage Blob Data Contributor`
attribué à l’identité de bootstrap.

## Pourquoi le bootstrap utilise un state local

Le backend n’existe pas encore au début. Le premier `apply` enregistre donc le
state localement, uniquement le temps de créer le Storage Account. Il est
ensuite migré immédiatement vers Azure Blob. Le fichier local est ignoré par
Git et doit être supprimé uniquement après vérification de la migration.

## Préparation locale

1. Vérifier le tenant et la souscription avec `az account show`.
2. Copier `terraform.tfvars.example` vers `terraform.tfvars`.
3. Renseigner un centre de coût approuvé, un nom de Storage Account disponible
   globalement et l’IPv4 publique de la machine de bootstrap, sans suffixe
   CIDR `/32`.
4. Vérifier que l’identité possède le droit de créer les ressources et
   d’attribuer le rôle Blob à elle-même.

## Exécution contrôlée

```bash
terraform init
terraform fmt -check
terraform validate
terraform plan -out=tfplan

# Après lecture du plan et approbation explicite seulement :
terraform apply tfplan
```

L’attribution RBAC peut demander quelques minutes de propagation. Si la création
du conteneur échoue après l’attribution du rôle, attendre puis relancer le même
`terraform apply` : Terraform convergera sans créer de doublon.

## Migration du state

Après un apply réussi, créer `backend.tf` à partir de `backend.tf.example` et
`backend.hcl` à partir de `backend.hcl.example`, puis exécuter :

```bash
cp backend.tf.example backend.tf
cp backend.hcl.example backend.hcl
terraform init -migrate-state -backend-config=backend.hcl
terraform state list
```

Le second ordre vérifie que Terraform lit bien le state distant. Ce n’est
qu’après cette vérification que le fichier `terraform.tfstate` local peut être
retiré. Ne jamais commiter `terraform.tfvars`, `backend.tf`, `backend.hcl`, un
plan ou un state : ils sont ignorés par la racine du dépôt.
