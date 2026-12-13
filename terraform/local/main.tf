resource "local_file" "practice_note" {
  filename        = "${path.module}/generated.txt"
  content         = "Terraform created this local practice file.\n"
  file_permission = "0644"
}
