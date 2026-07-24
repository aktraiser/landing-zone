# Baseline de gouvernance Azure

> Statut : proposition de travail pour la [US-001](https://github.com/aktraiser/landing-zone/issues/1).
> Aucun élément de ce document ne déclenche la création d’une ressource Azure.

## Objectif

Définir les règles qui s’appliqueront à toute ressource de la Landing Zone avant
le premier `terraform apply` : identité, traçabilité, coûts et audit.

## Contexte connu

| Élément | Valeur |
|---|---|
| Souscription de développement | `2eedbc9c-890c-4a03-a831-c8f12810373a` |
| Région envisagée | `francecentral` |
| Source Git | `aktraiser/landing-zone` |
| Orchestrateur CI/CD | Azure DevOps |
| État actuel | Aucune ressource de Landing Zone créée |

## Tags obligatoires

| Tag | Exemple dev | But |
|---|---|---|
| `environment` | `dev` | Séparer les environnements |
| `project` | `landing-zone` | Identifier le produit |
| `owner` | `soft-it-platform` | Responsabilité opérationnelle |
| `cost-center` | `to-be-confirmed` | Imputation et budget |
| `data-classification` | `internal` | Politique de données |
| `managed-by` | `terraform` | Détecter les ressources hors IaC |

`cost-center` est volontairement à confirmer. Aucun déploiement de production ne
sera autorisé tant que cette valeur et le budget n’auront pas été décidés.

## Identités et accès

- GitHub est la source de vérité des fichiers et des Pull Requests.
- Azure DevOps exécute les plans et les applies avec une identité fédérée Entra.
- Les pipelines n’utilisent ni client secret Azure durable, ni clé stockée dans
  GitHub, Azure DevOps ou Terraform state.
- Les permissions de `plan` et de `apply` sont séparées ; l’apply est soumis à
  une approbation d’environnement.
- Le rôle `Owner` humain est limité au bootstrap et sera remplacé par des rôles
  ciblés documentés.

## Audit et observabilité Azure

Avant de déployer AKS, nous définirons et appliquerons par Terraform :

1. une destination centrale Log Analytics pour les diagnostics ;
2. les paramètres de diagnostic des ressources critiques ;
3. le flux des Activity Logs de la souscription vers cette destination ;
4. une stratégie de conservation adaptée à l’environnement ;
5. les alertes de coût et les preuves de leur déclenchement.

Les valeurs de rétention et de budget sont des décisions de la US-001 ; elles ne
doivent pas être inventées dans les fichiers Terraform.

## Sortie attendue de la US-001

- Tags codés dans les variables et modules Terraform.
- Modèle de budget et seuils validés.
- Destination d’audit et rétention validées.
- Matrice des identités de bootstrap documentée.
- Preuve que les diagnostics et les Activity Logs atteindront la destination
  retenue.
