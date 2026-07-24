# Baseline de gouvernance Azure

> Statut : baseline de développement proposée pour la [US-001](https://github.com/aktraiser/landing-zone/issues/1).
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
| `cost-center` | `soft-it-rnd` | Imputation et budget du développement |
| `data-classification` | `internal` | Politique de données |
| `managed-by` | `terraform` | Détecter les ressources hors IaC |

Le centre de coût de développement retenu est `soft-it-rnd`. Il pourra être
remplacé par un code financier dédié avant l’ouverture d’un environnement de
production.

## Baseline de coût — développement

| Élément | Décision de départ | Pourquoi |
|---|---|---|
| Scope | Souscription, filtrée par les tags `project`, `environment` et `cost-center` | Inclure les futurs coûts AKS, WAF et réseau sans inclure les autres projets |
| Budget mensuel | `150 EUR` | Limite prudente pour une plateforme de dev/pilote ; révisable avant AKS et WAF |
| Alertes de coût réel | 50 %, 75 %, 90 % et 100 % | Détecter tôt une dérive |
| Alertes de prévision | 75 %, 90 % et 100 % | Anticiper un dépassement avant la fin du mois |
| Réaction à 90 % | Revue obligatoire avant tout nouvel apply non essentiel | Éviter une croissance non maîtrisée |
| Réaction à 100 % | Aucun nouvel apply sans décision explicite du responsable | Les budgets Azure alertent ; ils ne coupent pas les ressources |

Le montant est exprimé dans la devise de facturation de la souscription : Azure
ne permet pas de choisir la devise d’un budget. Le budget sera augmenté de
manière explicite lorsqu’AKS, Front Door ou un pare-feu rendront ce plafond
insuffisant.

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

La destination proposée est un Log Analytics Workspace dédié nommé
`law-alz-ops-dev-frc`, créé dans le même périmètre régional que la Landing Zone.
Avant de déployer AKS, nous définirons et appliquerons par Terraform :

1. une destination centrale Log Analytics pour les diagnostics ;
2. les paramètres de diagnostic des ressources critiques ;
3. le flux des Activity Logs de la souscription vers cette destination ;
4. une stratégie de conservation adaptée à l’environnement ;
5. les alertes de coût et les preuves de leur déclenchement.

### Rétention de départ

| Donnée | Rétention interactive | Archivage long terme | Règle |
|---|---:|---|---|
| Logs opérationnels plateforme | 30 jours | Non au MVP | Investigation et maîtrise du coût |
| `AzureActivity` | 90 jours | Non au MVP | Audit des opérations de contrôle Azure |
| Logs de sécurité ou données sensibles | À définir par contrat | À définir par contrat | Ne jamais conserver du contenu métier par défaut |

### Matrice de diagnostic initiale

| Source | Destination | Preuve recherchée |
|---|---|---|
| Activity Log de la souscription | `AzureActivity` dans Log Analytics | Qui a créé, modifié ou supprimé une ressource Azure |
| Terraform / Azure DevOps | Logs du pipeline et identifiant de révision | Quelle révision a demandé un changement |
| Key Vault | Diagnostics vers Log Analytics | Accès et échecs d’accès aux secrets |
| AKS, ACR, Front Door/WAF et PaaS | Diagnostics ciblés vers Log Analytics | Événements de sécurité, disponibilité et opérations |

Les catégories de diagnostic seront choisies par ressource. Nous n’activerons
pas aveuglément `allLogs` : certains journaux coûtent cher ou peuvent contenir
des données inutiles. Aucune rétention ne sera configurée dans un ancien
paramètre de diagnostic vers Storage ; elle sera gérée au niveau des tables
Log Analytics ou par une politique de cycle de vie Storage si un archivage est
un jour requis.

## Sortie attendue de la US-001

- Tags codés dans les variables et modules Terraform.
- Modèle de budget et seuils validés.
- Destination d’audit, matrice de diagnostics et rétention validées.
- Matrice des identités de bootstrap documentée.
- Preuve que les diagnostics et les Activity Logs atteindront la destination
  retenue.
