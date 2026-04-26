-- Seed: default workflows
INSERT INTO workflows (id, name, description, status)
VALUES ('wf_default', 'Default Workflow', 'A placeholder workflow', 'active')
ON CONFLICT (id) DO NOTHING;
