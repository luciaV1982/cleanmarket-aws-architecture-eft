resource "aws_sns_topic" "soporte_ordenes" {
  name = "${var.project_name}-alertas-soporte"

  tags = {
    Name = "${var.project_name}-alertas-soporte"
  }
}

resource "aws_cloudwatch_metric_alarm" "ordenes_atrasadas" {
  alarm_name          = "${var.project_name}-ordenes-atrasadas"
  alarm_description   = "Mensajes pendientes con antiguedad superior a 5 minutos."
  namespace           = "AWS/SQS"
  metric_name         = "ApproximateAgeOfOldestMessage"
  statistic           = "Maximum"
  period              = 60
  evaluation_periods  = 2
  threshold           = 300
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"

  dimensions = {
    QueueName = aws_sqs_queue.orders.name
  }

  alarm_actions = [aws_sns_topic.soporte_ordenes.arn]
}

resource "aws_cloudwatch_metric_alarm" "ordenes_dlq" {
  alarm_name          = "${var.project_name}-ordenes-en-dlq"
  alarm_description   = "Se detectaron mensajes en la cola DLQ."
  namespace           = "AWS/SQS"
  metric_name         = "ApproximateNumberOfMessagesVisible"
  statistic           = "Maximum"
  period              = 60
  evaluation_periods  = 2
  threshold           = 0
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"

  dimensions = {
    QueueName = aws_sqs_queue.orders_dlq.name
  }

  alarm_actions = [aws_sns_topic.soporte_ordenes.arn]
}

# Suscripcion del equipo de soporte a las alertas SNS

resource "aws_sns_topic_subscription" "correo_soporte" {
  topic_arn = aws_sns_topic.soporte_ordenes.arn
  protocol  = "email"
  endpoint  = "am.villalobos@duocuc.cl"
}