variable "name_prefix" {
  type = string
}

variable "location" {
  type = string
}

variable "resource_group_id" {
  type = string
}

variable "resource_group_name" {
  type = string
}

variable "developer_group_object_id" {
  type    = string
  default = ""
}

variable "tags" {
  type = map(string)
}
