-- Keep future capabilities in the catalog, but do not sell unfinished work.
-- Existing subscriptions retain their frozen snapshots; API enforcement also
-- rejects features marked not_implemented until their implementation changes.
UPDATE public.subscription_plans
SET features = (COALESCE(features, '{}'::json)::jsonb ||
    '{"offline":false,"weekly_chart":false,"voice_input":false}'::jsonb)::json
WHERE code = 'discovery';

UPDATE public.subscription_plans
SET features = (COALESCE(features, '{}'::json)::jsonb ||
    '{"offline":false,"weekly_chart":false,"voice_input":false,
      "rankings":false,"image_export":false}'::jsonb)::json
WHERE code = 'basic';

UPDATE public.subscription_plans
SET features = (COALESCE(features, '{}'::json)::jsonb ||
    '{"offline":false,"weekly_chart":false,"voice_input":false,
      "rankings":false,"image_export":false,
      "workspace_restaurant":false,"workspace_hospitality":false,
      "workspace_import_export":false,"alerts":false,"full_debts":false,
      "csv_export":false,"analytics":false}'::jsonb)::json
WHERE code = 'standard';

UPDATE public.subscription_plans
SET features = (COALESCE(features, '{}'::json)::jsonb ||
    '{"offline":false,"weekly_chart":false,"voice_input":false,
      "rankings":false,"image_export":false,
      "workspace_restaurant":false,"workspace_hospitality":false,
      "workspace_import_export":false,"alerts":false,"full_debts":false,
      "csv_export":false,"analytics":false,"assistant_advanced":false,
      "forecasts":false,"anomalies":false}'::jsonb)::json
WHERE code = 'complete';

