# Trainer Backend

The client and schema for the Trainer app's backend. Two Supabase projects keep development trials away from real users.

## Language

**Test environment**:
The Supabase project used for development and integration trials. Accounts and training data there belong to that work.
_Avoid_: Staging, dev, live

**Production environment**:
The Supabase project that serves real users.
_Avoid_: Live
