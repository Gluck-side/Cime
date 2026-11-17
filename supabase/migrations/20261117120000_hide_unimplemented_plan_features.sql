-- Keep future capabilities in the catalog, but do not sell unfinished work.
-- Existing subscriptions retain their frozen snapshots; API enforcement also
-- rejects features marked not_implemented until their implementation changes.
UPDATE public.subscription_plans
SET features = (COALESCE(features, '{}'::json)::jsonb ||
    '{"weekly_chart":false}'::jsonb)::json
WHERE code = 'discovery';

UPDATE public.subscription_plans
SET features = (COALESCE(features, '{}'::json)::jsonb ||
    '{"weekly_chart":false,"rankings":false,"image_export":false}'::jsonb)::json
WHERE code = 'basic';

UPDATE public.subscription_plans
SET features = (COALESCE(features, '{}'::json)::jsonb ||
    '{"weekly_chart":false,"rankings":false,"image_export":false,
      "alerts":false,"csv_export":false,"analytics":false}'::jsonb)::json
WHERE code IN ('standard', 'complete');

