# Décision d’architecture réseau — Landing Zone SOFT IT

> Statut : proposé pour validation dans [US-004](https://github.com/aktraiser/landing-zone/issues/4).
> Cette décision ne crée aucun VNet. La création Terraform appartient à l’US-005.

## Décision

La plateforme centrale SOFT IT utilisera un VNet dédié de développement,
`vnet-alz-platform-dev-frc`, avec l’espace d’adressage `10.64.0.0/16`.

AKS sera un cluster privé. Son trafic sortant sera forcé par une route définie
par l’utilisateur (UDR) vers **Azure Firewall Standard**. Le trafic entrant
public ne passera pas par le VNet : Azure Front Door Premium et son WAF seront
le point d’entrée global, puis atteindront une origine privée dans le VNet.

```mermaid
flowchart LR
    Internet[Utilisateurs Web / Teams / Slack]
    AFD[Azure Front Door Premium + WAF]
    PLS[Private Link Service]
    GW[Agentgateway interne sur AKS]
    AKS[AKS privé]
    FW[Azure Firewall Standard]
    InternetServices[Azure APIs et Internet autorisés]
    PE[Private Endpoints : ACR, Key Vault, données]
    DNS[Azure Private DNS]

    Internet -->|HTTPS 443| AFD
    AFD -->|Private Link| PLS
    PLS -->|HTTPS / gRPC| GW
    GW --> AKS
    AKS -->|UDR 0.0.0.0/0| FW
    FW -->|règles FQDN et réseau| InternetServices
    AKS -->|privé| PE
    DNS --> PE
    AKS --> DNS
```

## Vérification de l’espace IP

Le 24 juillet 2026, l’inventaire de la souscription Azure ne contient aucun
VNet. `10.64.0.0/16` ne chevauche donc aucune plage Azure existante de cette
souscription.

Cette validation est limitée à la souscription : avant tout VPN, ExpressRoute
ou peering avec un réseau client/corporate, l’équipe devra faire valider cette
plage par l’IPAM concerné. Sans cette validation externe, aucune connectivité
hybride ne sera créée.

## Plan de sous-réseaux réservé

| Sous-réseau | CIDR | Rôle | Décision |
|---|---:|---|---|
| `AzureFirewallSubnet` | `10.64.0.0/26` | Azure Firewall Standard | Créé en US-005 ; ce nom et ce `/26` sont imposés par Azure |
| `AzureFirewallManagementSubnet` | `10.64.0.64/26` | Gestion du Firewall en mode forced tunneling | Réservé, non créé au MVP |
| `snet-aks-system` | `10.64.2.0/23` | Nœuds système AKS | Créé en US-005 |
| `snet-aks-user` | `10.64.4.0/22` | Nœuds et workloads applicatifs AKS | Créé en US-005 |
| `snet-private-endpoints` | `10.64.8.0/24` | Endpoints privés PaaS | Créé en US-005 |
| `snet-private-link-service` | `10.64.9.0/24` | Origines privées exposées à Front Door | Créé seulement avec US-009 |
| `snet-app-gateway-reserved` | `10.64.10.0/24` | Réserve pour Application Gateway v2 | Non créé ; Front Door/WAF est le choix initial |
| `snet-shared-services` | `10.64.11.0/24` | Agents CI privés ou services d’administration | Réservé |
| Réserve d’extension | `10.64.16.0/20` | Nouveaux pools ou services | Non attribuée |

Le dimensionnement AKS suppose Azure CNI Overlay, à confirmer au moment de
l’US-007 : les pods n’épuisent alors pas les IP du VNet. Les deux subnets AKS
restent distincts afin de séparer les composants critiques des workloads IA et
de permettre des politiques et routes évolutives.

## Sortie Internet : Azure Firewall Standard

| Choix | Décision | Justification |
|---|---|---|
| SKU | Azure Firewall **Standard** | Filtrage L3–L7, règles FQDN, proxy DNS, intelligence de menace et catégories web |
| Egress AKS | `userDefinedRouting` + route `0.0.0.0/0` vers l’IP privée du Firewall | Une seule sortie contrôlée ; AKS ne crée pas d’IP publique sortante |
| Règles initiales | deny-by-default, puis allow-list AKS, Azure Container Registry, Key Vault, Azure Monitor, Entra ID, dépôts et LLM autorisés | Réduire l’exfiltration et rendre chaque ouverture justifiable |
| IP publiques du Firewall | une en développement ; capacité revue avant production | Le nombre dépendra du volume de connexions et du risque de SNAT exhaustion |
| TLS inspection | non au MVP | Elle exigerait une PKI, la distribution d’un certificat de confiance et une analyse juridique ; Premium sera une décision distincte |
| NAT Gateway | non | Azure Firewall assure le SNAT de sortie ; ajouter un NAT Gateway créerait un chemin concurrent |

Azure Firewall est facturé avec une part fixe horaire et une part variable selon
les données traitées. Le budget actuel de 150 est une baseline d’audit : il ne
constitue pas une autorisation financière de déployer le Firewall. Avant l’US-005,
le budget devra être révisé dans le calculateur Azure avec l’offre SOFT IT et la
région France Central.

## DNS privé

Le VNet utilisera Azure-provided DNS au MVP. Aucune zone privée ne sera créée
« au cas où » : chaque zone sera ajoutée avec le PaaS qui la consomme et liée au
VNet par Terraform.

| Besoin | Zone privée attendue | Moment |
|---|---|---|
| API server AKS privé | `privatelink.francecentral.azmk8s.io` | US-007, si zone AKS gérée par la plateforme |
| Azure Container Registry privé | `privatelink.azurecr.io` | US-006 |
| Key Vault privé | `privatelink.vaultcore.azure.net` | US-006 |
| Stockage objet privé | `privatelink.blob.core.windows.net` | US-006 / données |
| PostgreSQL privé | `privatelink.postgres.database.azure.com` | US-006 / données |

Le backend Terraform reste temporairement accessible depuis le poste de
bootstrap, à travers son firewall IP. Il ne recevra un Private Endpoint que
lorsque le runner Azure DevOps disposera d’un chemin privé ; le rendre privé
aujourd’hui casserait le bootstrap local.

## Matrice des flux

| Source | Destination | Flux | Contrôle | Justification |
|---|---|---|---|---|
| Internet | Front Door + WAF | HTTPS 443 | WAF, règles managées, rate limit | Distribution Web, widget et API |
| Front Door | Origine privée Agentgateway | HTTPS / gRPC | Private Link, aucune IP publique de l’origine | Entrée applicative unique |
| AKS | Azure Firewall | Tout egress via UDR | Route `0.0.0.0/0`, NSG de subnet | Aucun chemin de sortie direct |
| Azure Firewall | Azure/Microsoft/Internet | TLS 443, ports AKS nécessaires | Règles FQDN, tags Azure et journalisation | Dépendances cluster et applications validées |
| AKS | PaaS privé | TLS 443, PostgreSQL 5432, Redis selon service | Private Endpoint, Private DNS, NSG ciblé | Secrets, images et données sans Internet |
| Opérateurs autorisés | API AKS privée | HTTPS 443 | Entra ID + accès réseau privé (VPN/Bastion à décider) | Administration, jamais depuis Internet public |
| Azure DevOps | Azure Resource Manager | HTTPS 443 | OIDC Entra, RBAC minimal | Plan et apply sans secret durable |

Un NSG reste utile pour segmenter les subnets, mais il ne filtrera pas les FQDN
AKS : ces destinations n’ont pas d’IP stables. Le filtrage egress d’AKS est donc
porté par le Firewall et l’UDR, non par une liste d’IP dans un NSG.

## Conséquences pour l’US-005

L’US-005 pourra créer seulement : le Resource Group réseau, le VNet, les trois
subnets actifs (`AzureFirewallSubnet`, AKS, Private Endpoints), des NSG
minimaux, les tables de routes et les liens DNS requis. Elle ne créera pas AKS,
Front Door, WAF, ACR ou Key Vault.

L’apply de l’US-005 exigera une approbation explicite du coût du Firewall. Si
cette approbation n’est pas donnée, le VNet pourra être créé sans Firewall mais
aucun cluster AKS ne devra y être déployé tant que la stratégie egress ne sera
pas réellement appliquée.

## Références

- [Sous-réseaux Azure et tailles minimales](https://learn.microsoft.com/en-us/azure/networking/design-guide/vnets-subnets)
- [AKS avec UDR et egress contrôlé](https://learn.microsoft.com/en-us/azure/aks/egress-udr)
- [Filtrer l’egress AKS avec Azure Firewall](https://learn.microsoft.com/en-gb/azure/aks/limit-egress-traffic)
- [AKS privé et DNS privé personnalisé](https://learn.microsoft.com/fr-fr/azure/aks/private-clusters)
- [Comparaison des SKU Azure Firewall](https://learn.microsoft.com/en-ie/azure/firewall/choose-firewall-sku)
- [Modèle de facturation Azure Firewall](https://azure.microsoft.com/en-us/pricing/details/azure-firewall/)
