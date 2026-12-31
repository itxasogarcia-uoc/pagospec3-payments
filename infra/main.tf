# Almacen de justificantes de pago. Solo se analiza; no se despliega.
resource "aws_s3_bucket" "receipts" {
  bucket = "pagospec3-receipts-lab"
}

resource "aws_s3_bucket_public_access_block" "receipts" {
  bucket                  = aws_s3_bucket.receipts.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_security_group" "api" {
  name        = "pagospec3-api"
  description = "Trafico interno hacia la API"

  ingress {
    description = "HTTPS desde la red interna"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["10.0.0.0/16"]
  }
}
