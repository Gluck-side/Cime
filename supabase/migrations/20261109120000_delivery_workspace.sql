-- Basic-tier workspace for small delivery businesses.
INSERT INTO public.workspace_types(code, label, enabled)
VALUES ('delivery', 'Livraison', true)
ON CONFLICT (code) DO UPDATE SET label = EXCLUDED.label;

ALTER TABLE public.workspace_domain_records
  DROP CONSTRAINT workspace_domain_records_domain_check;
ALTER TABLE public.workspace_domain_records
  ADD CONSTRAINT workspace_domain_records_domain_check CHECK (
    domain IN ('family','business','association','agriculture','livestock',
               'restaurant','hospitality','import_export','delivery')
  );
