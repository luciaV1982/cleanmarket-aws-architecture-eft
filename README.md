# CleanMarket - AWS Cloud Architecture EFT

Proyecto desarrollado para la Evaluación Final Transversal
de Arquitectura Cloud - ARY1102, Duoc UC.

Autora: Amparo Lucía Villalobos Ospina.

## Descripción

CleanMarket es una aplicación de comercio electrónico
implementada mediante una arquitectura híbrida que combina
PaaS y Serverless dentro de AWS.

La solución incorpora escalabilidad automática, alta
disponibilidad, procesamiento asíncrono, idempotencia,
seguridad de red y monitoreo proactivo.

## Arquitectura implementada

| Servicio | Responsabilidad |
|---|---|
| Amazon S3 | Frontend estático |
| API Gateway | 10 operaciones REST y 6 rutas |
| Application Load Balancer | Distribución de tráfico hacia EKS |
| Amazon EKS | Orquestación de 4 microservicios CRUD |
| Amazon ECR | 4 repositorios de imágenes Docker |
| AWS Lambda | 3 funciones Serverless |
| Amazon DynamoDB | Carrito y seguimiento de órdenes |
| Amazon SQS | Procesamiento asíncrono |
| SQS DLQ | Gestión de mensajes fallidos |
| Amazon RDS MySQL | Persistencia de productos y órdenes |
| Amazon CloudWatch | Monitoreo, logs y alarmas |
| Amazon SNS | Notificaciones a soporte TI |
| VPC Endpoint | Acceso privado a DynamoDB |
| NAT Gateway | Conectividad de salida desde subredes privadas |
| Terraform | Infraestructura como código |

## Configuración técnica

- Región: us-east-1.
- VPC: 10.36.0.0/22.
- Dos zonas de disponibilidad.
- Seis subredes distribuidas en tres capas.
- Dos nodos EKS t3.medium.
- Cuatro microservicios CRUD.
- Ocho pods iniciales.
- HPA: CPU objetivo 70%, mínimo 2 y máximo 5 pods
  por microservicio.
- RDS MySQL Multi-AZ.
- DynamoDB On-Demand.
- TTL del carrito: 24 horas.
- TTL del seguimiento de órdenes: 30 días.
- SQS Visibility Timeout: 360 segundos.
- SQS maxReceiveCount: 3.
- DLQ: retención configurada de 14 días.

## Mejoras implementadas

- Idempotencia mediante OrderId, restricción UNIQUE
  y ON DUPLICATE KEY UPDATE.
- Protección del carrito mediante versiones de elementos.
- Validación de registros expirados en DynamoDB.
- Confirmación de compras basada en el estado real de la orden.
- Alarmas de CloudWatch para antigüedad de mensajes en SQS
  y presencia de mensajes en DLQ.
- Notificaciones automáticas mediante Amazon SNS.
- Acceso privado a DynamoDB mediante VPC Endpoint.
- Automatización de despliegue mediante PowerShell V4.
- Separación de estados Terraform por cuenta AWS.
- Validación preventiva de manifiestos Kubernetes portables.

## Estructura del repositorio

```text
02_Codigo/
  desarrolloappEFT/
    S3Frontend/
    microserviciosEKSBackend/
    lambda/
    k8s/
    scripts/
    tests/
    init.sql

03_Infraestructura/
  terraform/
  scripts/
```

## Requisitos

- AWS CLI
- Terraform
- Docker
- kubectl
- Python
- Node.js
- PowerShell
- Cuenta AWS con permisos adecuados

## Preparación del frontend

Desde la raíz del repositorio:

```powershell
Copy-Item `
  ".\02_Codigo\desarrolloappEFT\S3Frontend\js\config.example.js" `
  ".\02_Codigo\desarrolloappEFT\S3Frontend\js\config.js"
```

La automatización configura la URL correspondiente al
API Gateway durante el despliegue.

## Automatización V4

Validación inicial:

```powershell
.\03_Infraestructura\scripts\cleanmarket-lab-v4.ps1 `
  -Mode Check -AccountId "<AWS_ACCOUNT_ID>"
```

Despliegue:

```powershell
.\03_Infraestructura\scripts\cleanmarket-lab-v4.ps1 `
  -Mode Deploy -AccountId "<AWS_ACCOUNT_ID>"
```

Validación funcional:

```powershell
.\03_Infraestructura\scripts\cleanmarket-lab-v4.ps1 `
  -Mode Validate -AccountId "<AWS_ACCOUNT_ID>"
```

Destrucción controlada:

```powershell
.\03_Infraestructura\scripts\cleanmarket-lab-v4.ps1 `
  -Mode Destroy -AccountId "<AWS_ACCOUNT_ID>"
```

Reemplazar AWS_ACCOUNT_ID por el identificador real de
la cuenta utilizada.

La automatización fue desarrollada para AWS Learner Lab.
Otras cuentas pueden requerir ajustes de permisos y roles IAM.

## Pruebas realizadas

- Operaciones CRUD.
- Flujo completo de compra.
- Escalamiento horizontal mediante HPA.
- Recuperación automática de pods.
- Reprocesamiento idempotente de órdenes.
- Trazabilidad mediante CloudWatch.
- Validación controlada de notificaciones SNS.

## Seguridad

Este repositorio excluye credenciales, contraseñas,
estados Terraform, configuraciones privadas, respaldos
y archivos particulares del laboratorio.

Los documentos académicos y las evidencias se mantienen
fuera del repositorio hasta completar su revisión.

## Consideraciones

Proyecto académico desarrollado para demostrar
competencias de arquitectura cloud.

El despliegue de recursos AWS puede generar costos.
Se recomienda validar los permisos, revisar los planes
de Terraform y destruir los recursos cuando ya no se
necesiten.
