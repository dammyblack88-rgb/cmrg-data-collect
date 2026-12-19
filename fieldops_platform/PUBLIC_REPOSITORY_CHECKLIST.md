# Public Repository CMRG Checklist

The repository is public for CMRG source access and controlled future developer
handover. Public source is not production access or proof of data ownership.

## CMRG account actions

- create or adopt a CMRG-owned GitHub organisation;
- transfer `cmrg-data-collect` to that organisation;
- require MFA for CMRG owners and maintainers;
- replace personal repository owners with named CMRG teams;
- make CMRG's domain, hosting, database, SMTP and media accounts organisation-owned;
- revoke developer access after final acceptance;
- keep production secrets outside source control.

## Repository controls

The repository should use:

- `main` branch protection;
- at least one approving review;
- passing CI before merge;
- restricted direct pushes;
- restricted force-push and branch deletion;
- dependency and secret-scanning alerts;
- environment-separated staging and production deployment rules;
- a named CMRG security, operations and privacy owner.
