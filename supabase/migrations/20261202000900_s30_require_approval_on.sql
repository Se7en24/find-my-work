-- D30: switches the gate on. Kept apart so it can be held back until the app and the admin site have the screens. Rollback = set both values back.
update app_private.app_config set value = jsonb_set(value, '{required}', 'true') where key = 'approval';
update app_private.app_config set value = jsonb_set(value, '{first_job_review}', 'false') where key = 'jobs';          -- D30 #1: the phone approval replaces the first-job hold
