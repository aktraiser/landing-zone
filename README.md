# SOFT IT Landing Zone

Ce dépôt contient la Landing Zone Azure de la plateforme IA centrale SOFT IT.
Il ne contient pas les agents métier : il contient le socle sécurisé et
auditable qui les accueillera plus tard.

## Responsabilités

- **GitHub** : code Terraform, documentation, Issues et Pull Requests.
- **Azure DevOps** : pipelines CI/CD, contrôles et approbations de déploiement.
- **Terraform** : ressources Azure et bootstrap contrôlé.
- **Argo CD** : workloads Kubernetes après la création d’AKS.

## Ordre de construction

1. Gouvernance, audit et identité de déploiement.
2. État Terraform distant et réseau sécurisé, après validation du [contrat réseau](docs/network/network-architecture-decision.md).
3. ACR, Key Vault, identités managées et AKS.
4. Argo CD, Front Door et WAF.
5. Agentgateway, registry interne et runtime.

## Suivi

Le travail est suivi dans les GitHub Issues. La première fondation est
[US-001 — Établir la gouvernance et l’audit Azure](https://github.com/aktraiser/landing-zone/issues/1).

## Règles

- Aucun secret, jeton, certificat ou état Terraform dans Git.
- Toute modification d’infrastructure passe par Terraform et une Pull Request.
- Les ressources cloud sont taguées et envoient leurs diagnostics vers le
  dispositif d’audit défini dans `foundation/governance`.
- Aucun `terraform apply` n’est lancé depuis une branche non protégée.
