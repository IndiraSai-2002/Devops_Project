output "created_file" {
  description = "Path to the file created by Terraform."
  value       = local_file.practice_note.filename
}
