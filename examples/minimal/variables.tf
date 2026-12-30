variable "loc" {
  description = "Short AWS region code of the region the provider works in (for example euw2). An organisation itself has no region."
  type        = string
  default     = "euw2"
}

variable "regions" {
  description = "Map of short region codes to AWS region names."
  type        = map(string)
  default = {
    euw1 = "eu-west-1"
    euw2 = "eu-west-2"
    eun1 = "eu-north-1"
    use1 = "us-east-1"
  }
}
