# LNUGuide

LNUGuide is a Flutter application for a hybrid university guidance management
system. It targets Flutter Web and Android, uses Material 3, and includes
Firebase-backed live features alongside earlier UI demonstrations.

## Live assessments and teacher evaluations

Guidance Personnel save an assessment or evaluation draft, then use its
**Actions > Publish** menu. Assessments are assigned to selected year levels
in the publish dialog; evaluation departments and year levels are selected in
the editor. The assigned department is separate from the teacher's department
and uses the exact College value in student profiles; spelling and capitalization
must match. Only verified students matching both the department and year can
open or submit an evaluation. Previously published evaluations without an
assigned department remain closed until Guidance updates and republishes them.
Choose a date and time in Philippine Standard Time (PHT, UTC+08:00) when
publishing. The deadline is set at publication, not stored in an unpublished
draft. Use **Actions > Extend or reopen deadline** on a published form to
change its deadline without creating a version or removing drafts and
submissions. At the deadline the server rejects further draft saves and
submissions; already submitted answers remain available to view. Each publication creates a new version;
editing a draft does not change an already published version. Publish again
to make edits visible to students.

Both form types offer the same actions menu. Unpublish and Archive hide a form
from students without deleting its versions or responses. Move to Draft hides
the form and restores an archived form to the drafts list. **Move to Trash**
retains the form and responses; **Restore** returns it to its previous status.
Forms placed in the older Deleted list before previous-status tracking was
added restore as drafts.
**Delete Forever** irreversibly deletes the form, versions, and responses.
Guidance must confirm that permanent deletion complies with institutional
retention requirements. Duplicate creates a separate draft without copying responses.
Submission totals count submitted responses across all versions. Legacy forms
with a previously archived draft and a still-published version are labelled
accordingly; choosing Archive hides the published version.
Unpublished forms are included in the Drafts filter and display an
**Unpublished** status until moved to Draft or published again.

Verified students see the forms assigned to their year level on the dashboard.
The answering flow shows an introduction, one question at a time, required-answer
validation, review and submission confirmation. Changes are automatically
saved as drafts through the authenticated response endpoint; students can
resume the same version on another device after the save completes. Save
errors are shown with a retry option, and leaving with unsaved changes requires
confirmation. Simultaneous edits on different devices are not merged; use one
device at a time. Submission is allowed once per version while it is open.
Guidance can preview drafts using the same answering interface without saving.
Submissions are identified, not anonymous. Guidance can select **View
submissions** from the form's Actions menu and view actual responses by
version. Current assessment drafts do not configure scoring, so no score is
calculated for newly published assessments.

The Guidance student directory links assessment and teacher-evaluation
submissions to the student's Firebase UID, including retained versions of
unpublished or archived forms. Submitted answers are read-only and do not
display scores. Loading a profile listens to the form catalogue and its
versions and responses, so the number of listeners grows with retained forms.

The read-only submissions view lists students and submission dates for the
selected version. Select a student to review each recorded answer and navigate
between submissions. It does not display scores or grades. Student names and
IDs use the current live roster; unavailable profiles or dates are identified
explicitly. Version and submission data update from Firestore.

On the live student web dashboard, the next step prioritizes an open draft
and then the earliest deadline. Assessment progress counts submitted, draft,
and not-started assigned assessment versions; teacher evaluations are listed
separately. Counts are withheld if a response status fails to load.

Publishing and responses use the authenticated `form-publication` and
`form-response` server endpoints. Firestore keeps private versions and
responses separate from the student-facing form catalogue.

The Guidance dashboard counts only verified student profiles as registered
students; pending, rejected, and not-yet-submitted profiles are counted
separately as unverified. It also shows live counts for submitted
assessment and teacher-evaluation responses across retained versions, including
unpublished and archived forms. Counts require live Firestore listeners for
each form version.

## Sections, branching and announcement authors

- The form builder (assessments and teacher evaluations) groups questions into
  sections. Guidance can add, edit, duplicate, reorder and delete sections,
  give them titles and descriptions, and add "if the answer is X, go to
  section Y" rules (forward jumps or "Review and submit" only). "Preview as
  Student" runs the real student screen but never saves anything.
- Students see an introduction, one section per page, a progress bar,
  required-field checks, Firestore autosave, a review page and a submit
  confirmation. Skipped sections are not required and their answers are
  dropped on submit. One response per student per published version; nothing
  is scored.
- Announcements store the author's UID and full name (read from
  `guidanceProfiles/{uid}`). Older announcements without it show "Guidance
  Office" instead of an email.

## Guidance Personnel access

### Unified login (local work)

The login page offers Student and Guidance Personnel options before the
existing email OTP flow. The selected role is checked before issuing a
custom token, and the client checks the token claims before displaying a
session. Guidance sessions also call `guidance-access` to verify the matching
active staff record. This local version requires the corresponding updated
OTP and Guidance access endpoints; deploying the page alone is not sufficient.

The role-selection and session tests use fakes, not real email delivery.
Real end-to-end testing is still blocked in the isolated deployment because
its OTP endpoints are disabled. The pre-registration race described below
also remains unresolved; do not treat these changes as production-ready.

### Isolated web preparation

`scripts\prepare_isolated_web.js` builds into a new directory outside the
workspace, using the `lnuguide-invite-test-ad16f2` web application. The
isolated build only initializes on `https://lnuguide-invitation-isolated.vercel.app`;
an ordinary build refuses to initialize on that host. The isolated web API
key is pinned in the client configuration and checked against Firebase's
isolated app configuration during preparation. If the isolated key changes,
update the pin and tests before preparing another build. Preparation also
rejects production Firebase identifiers anywhere in the output, including
the production Android APK. Its server bundle pins
Firebase Admin to the isolated project and refuses missing or mismatched
credentials. This check does not prove that the service account has no
cross-project IAM grants; that must be independently reviewed.

The prepared bundle disables OTP request, OTP verification and the Brevo health
endpoint, so it cannot send email and normal email sign-in is unavailable.
It omits the production Android APK. The old live isolated deployment is not
changed by preparing the bundle. Do not deploy until the Vercel credential,
its IAM access, and the isolated Firebase security rules have been verified.
Example, using an unused directory outside the workspace:

```
node scripts\prepare_isolated_web.js C:\some-test-directory\isolated-web C:\src\flutter\bin\flutter.bat C:\Users\pc\AppData\Roaming\npm\firebase.cmd
```

**Phase 2 local work:** The active Guidance capability is now served by
`guidance-access`; the local `guidance-invitations` endpoint returns HTTP 410
for invitation actions. Its legacy `capabilities` action returns
`isHead: false` to an active Guidance session so older clients fail closed.
The obsolete local invitation implementation and personnel-management UI have
been removed. Historical invitation and audit records are not deleted. None
of these changes has been deployed to production.

The local student restriction and status-history API now authorizes any active
Guidance Personnel, including a verified legacy Head-labelled staff account.
This intentionally changes the previous Head-only policy to the selected
single-role model. Validation, audit records, and transaction-level authorization
remain in place. Student reactivation is not implemented.

### Developer pre-registration

**Experimental; synthetic test accounts only.** Do not use this tool for real
accounts, even in the isolated project. An already-issued student token can
still satisfy student Firestore rules after a staff record is created, and
concurrent OTP sign-in and pre-registration are not coordinated atomically.
The workflow is not a secure account migration or production-ready
pre-registration process.

`scripts\register_guidance.js` is restricted to the `demo-lnu` emulators or
the `lnuguide-invite-test-ad16f2` isolated project. It takes an existing,
enabled Firebase user with verified Gmail, an exact matching UID, and an
explicit confirmation flag. It refuses existing staff records, student records,
and conflicting user records, and writes the new staff record and an audit
event in one transaction. Example for a properly configured isolated service
account (never execute against production):

```
node scripts\register_guidance.js EXISTING_UID normalized@gmail.com --confirm-existing-account
```

Set `GUIDANCE_REGISTRATION_PROJECT` to the isolated project and configure
application-default credentials before running. The CLI's audit event records
the developer CLI as the source, not a separately authenticated human
operator; protect and monitor privileged credentials accordingly. The tool
does not migrate legacy accounts or change existing Firebase users. The caller
must independently confirm account ownership and authorization. Races with a
pre-existing student session and concurrent account changes need further
verification before this tool is production-ready.

The Guidance navigation no longer links to personnel management, and the local
invitation page shows a retirement notice. The Student Directory previously
called the invitation endpoint's `capabilities` action; its replacement uses
the dedicated `guidance-access` endpoint. Production migration to a single
Guidance role requires separate approval and security testing.

The currently deployed version still allows active Guidance Personnel to
send, resend, and revoke invitations; the local retirement does not alter it.
Historical invitation and audit records are retained. The standalone OTP
sign-in service still uses Brevo and is not retired.

### Student restrictions (local work in progress)

Do not deploy the local changes until compatibility, security, and scope
decisions have been verified and production deployment is authorized.

Head setup, role transfer and Head-only administration are retired from the
capstone scope. Active legacy staff labelled `head_guidance_counselor` remain
temporarily compatible as ordinary Guidance Personnel; this does not create
Head privileges. The existing `guidance` token role remains in place. Historical
governance and audit documents must not be deleted as part of the cleanup.

The local Firestore rules and protected Guidance endpoints now require a
matching staff UID, active state, and recognized role as well as a Guidance
token. Legacy staff records or email-only allowlist accounts without these
fields will be denied. Before any authorized deployment, inventory and
independently verify existing Guidance accounts and prepare a reviewed
migration; do not infer authorization or silently change production records.
The app clears session data on a Firestore permission-denied error, but
immediate detection in every already-open or offline session has not been
verified. Multi-step permanent form deletion started before deactivation is
not an atomic operation and still requires further review.

The local restriction API records the Guidance actor, previous and new account status,
reason, verification reference, attestation, and session-revocation outcome. It changes
only `accountStatus`, leaving enrollment verification and historical student
records intact. A failed revocation is reported explicitly and the account
remains restricted; retry the same operation. The reference and attestation
record the Guidance actor's assertion; neither independently verifies university records.
The university must establish an authorized process for checking the reference
against official records. Do not enter sensitive record contents as a reference.
The local Student Directory shows account status separately from enrollment
verification and lets an active Guidance user submit a restriction with a reason and official
verification reference after confirmation. The server independently checks active
Guidance authority. Active Guidance users can view the latest 50 recorded restriction events for a
student, including actor, time, reason, reference and revocation outcome.
Earlier changes made before audit recording may not appear. This history query
requires the `administrativeAudit` index in `firestore.indexes.json`; deploy it
only as part of an authorized, verified deployment.
Reactivation and complete cross-service
authorization are not yet implemented. These local pieces alone are not a
production-ready security solution.

## Live student profile and settings

Live Settings saves an Email notifications preference for each account.
Automated notification email delivery is not connected yet, so changing this
preference does not currently start or stop those emails. Sign-in verification
codes are separate and are still sent through Brevo.

After email OTP sign-in, a new student enters their profile, including their
college as free text, before submitting an official Student Load (PDF, JPG, JPEG,
or PNG, up to 5 MB). Files are stored in private Firestore chunks, not Firebase
Storage. Only the student and Guidance Personnel can read them. Upload progress
is shown as an indeterminate indicator because Firestore batch writes do not
provide byte-level upload progress.
The information form provides examples for each field and asks students to
match their academic and personal details to their enrollment document. The
signed-in Gmail address is displayed read-only.
Guidance Personnel review the document and approve or
reject the request before dashboard access. Rejected students can submit a
corrected document. Existing approved students remain approved; pending
legacy requests require a Student Load before approval. Documents are stored
privately in Firestore as chunks and readable only by the student and Guidance
Personnel. The enrollment review list can be searched by student name, ID, or
email alongside the status filters. Previously uploaded single-document files remain readable.

The Guidance Student and Teacher Directory has tabs for student records and a
Firestore-backed Teacher Directory. Teacher
codes are unique, case-insensitive identifiers; a teacher can have multiple
subject codes. Removing a teacher hides the record but reserves its code, while
existing evaluation versions and responses are retained. Evaluation drafts can
select a teacher and subject to fill their details. Published versions retain
their own snapshots, and republishing cannot change the teacher or subject code;
create a separate evaluation for a different teacher or subject. Existing
teacher-assignment records are not modified or automatically imported.
Publishing checks the selected teacher and subject against the current directory;
if details have changed, select them again before publishing.
Students can edit their name, contact number, home address, and date of birth.
Firestore rules prevent this operation from changing identity, academic, or
enrollment-review fields. The application uses the light maroon-and-white
theme. The live notification bell opens a shared popup showing Firestore-backed
messages, announcements, assigned forms, enrollment decisions, verification
requests, submissions and Emergency Support updates as applicable to each role.
Read receipts are stored per account in Firestore; opening an item or marking all
as read synchronizes across devices. Account preferences for noncritical updates
are saved to Firestore and control the popup and notification list. The general announcements,
messaging and assessment pages remain accessible regardless of preferences.
Emergency Support records are always visible in the notification screen;
there is currently no distinction between critical and noncritical emergency
updates. Browser and Android push delivery and proactive critical alerts are
not connected; the unsupported settings are disabled and no emergency
delivery guarantee is implied.
Guidance can set a report's priority to normal or urgent in its detail dialog.
Older and newly submitted reports remain unassigned until reviewed; urgency is
not inferred from a student's description. Urgent reports are sorted first in
the Guidance report list. Announcement archiving hides an item from students
without deleting it; editing an archived item and publishing it restores it.
Message updates show received messages and their existing read status, excluding
archived or personally hidden conversations. Assigned assessments and teacher
evaluations appear separately with live submission status and a link to the form.

Emergency Support offers student-focused concern categories in both live and
demo forms. Existing reports retain their original category labels, and older
installed clients can still submit their original categories. The form is not an
emergency hotline and may not be read immediately.

Guidance personnel can edit their own Firestore-backed profile and picture.
Employee ID is self-reported, not independently verified. Previously saved
position values are retained when editing other fields but are not displayed.
Profile photos are resized and stored in the user's private profile document;
Firestore rules restrict access to its Guidance owner.

## Live Direct Messaging

Verified students can start a conversation with an individual Guidance
account that has signed in. Both participants receive messages and unread
counts in real time. Opening a conversation marks its displayed messages as
read; the sender can see a **Seen** indicator.

Students see the Guidance personnel's saved profile name in the contact picker
and conversation list. A verified-student-only directory endpoint returns
the name and email, not the private profile; email is shown when a name has not
been provided or the directory cannot be loaded. Names refresh when messaging
opens, when choosing a contact, and when the app resumes.
Guidance sees the student's current profile name in existing conversations,
submitted form results, and Emergency Support. Reports retain the original
name at submission for the historical record.

Archive and unarchive affect only the current user's inbox. **Delete from
inbox** also affects only that user: it hides the conversation, retains its
messages indefinitely, and shows it again when the other participant sends
a new message. Choosing the same Guidance contact also restores a hidden
conversation. Firestore rules restrict access to the two participants.

Live messaging uses `lib/core/live/direct_message_repository.dart`,
`lib/features/messaging/presentation/live_direct_messaging_page.dart`, and
the rules in `firestore.rules`. The messaging screens under `lib/demo/` and
their preview interfaces remain separate from live conversations.

## Run the app

```shell
flutter pub get
flutter run -d chrome
```

For Android, select an available emulator or device in your Flutter tooling and
run `flutter run`.

## Deploy to Vercel

Build the static Flutter Web output, then deploy from the project root using
the Vercel CLI:

```shell
flutter build web
npx vercel --prod
```

Sign in to Vercel when prompted. `vercel.json` serves `build/web` and routes
application paths back to Flutter's entry point.

## Project structure

- `lib/app.dart` configures the app, title, and global theme.
- `lib/core/theme/` contains the shared colors and Material 3 theme.
- `lib/shared/widgets/` contains reusable buttons, form fields, cards, section
  headings, and responsive page layout.
- `lib/features/auth/presentation/` contains the login and OTP UI demonstration.
- `lib/features/student/presentation/` contains the student home dashboard preview.
- `lib/features/student/presentation/student_profile_page.dart` contains the
  student profile, edit form, and first-time setup preview.
- `lib/features/student/presentation/assessment_preview_page.dart` contains the
  four local assessment walkthroughs.
- `lib/features/messaging/presentation/messaging_page.dart` contains the
  student and guidance-personnel conversation UI preview.
- `lib/features/chatbot/presentation/guidance_chatbot_page.dart` contains a
  scripted, local-only student chatbot UI demonstration.
- `lib/features/emergency/presentation/emergency_report_preview_page.dart`
  contains an inactive-in-Demo-Mode emergency report form and local status
  preview.
- `lib/features/communications/presentation/` contains student announcement
  and notification previews, plus guidance announcement and notification UI.
- `lib/features/guidance/presentation/` contains the guidance dashboard overview.
- `lib/features/guidance/presentation/student_directory_page.dart` contains the
  local-demo student directory, search, and year filters.
- `lib/features/guidance/presentation/student_profile_preview_page.dart`
  contains the student profile; live profiles include UID-linked responses,
  while demo profiles use fictional records.
- `lib/features/guidance/presentation/assessment_management_preview_page.dart`
  contains fictional assessment completion, response, and result previews.
- `lib/features/guidance/presentation/emergency_reports_preview_page.dart`
  contains inactive emergency report list, detail, and unsaved note previews.
- `lib/features/guidance/presentation/guidance_profile_preview_page.dart`
  contains fictional staff profile details and local-only settings controls.
- `lib/demo/emergency_report_demo_data.dart` contains fictional report examples.
- `lib/demo/` contains temporary UI previews used to validate shared components.
- `lib/demo/student_dashboard_data.dart` contains fictional student dashboard data.
- `lib/demo/student_assessment_data.dart` contains the sample assessment questions
  and non-interpretive completion copy.
- `lib/demo/messaging_demo_data.dart` contains fictional conversation and
  message samples.
- `lib/demo/communication_demo_data.dart` contains fictional announcements and
  notifications.
- `lib/demo/guidance_dashboard_data.dart` contains fictional guidance dashboard metrics.
- `android/` and `web/` contain Flutter platform scaffolding.

## Original frontend demo milestones

The following sections describe the original Demo Mode and UI-preview work,
not the current live Firebase-backed features.

The original UI-M1–M11 scope is implemented: shared structure and theme;
demo login; student and guidance dashboards; student profile management;
four student assessment walkthroughs; messaging; announcements and
notifications; chatbot demonstration; inactive emergency form; responsive
navigation and frontend testing.

UI-M12 adds web-focused dashboard workspaces and phone-first next-step cards.
UI-M13 keeps role navigation visible and synchronized while feature previews
are open. UI-M14 routes system back through the active workspace and validates
keyboard traversal and screen-reader labels.

The remaining guidance-side scope is now implemented as well:

- UI-M15: assessment module cards, fictional completion counts, student
  response previews, and non-interpretive sample result screens.
- UI-M16: fictional emergency report list/details and local follow-up-note
  preview. Emergency reporting remains inactive; no report is received and
  notes are not saved.
- UI-M17: guidance personnel profile details and account-setting controls that
  update only temporary local screen state.

Later interface refinements:

- The student dashboard was simplified (welcome, next step, progress, guidance
  and support list, announcements, notifications).
- The desktop sidebar (`lib/shared/widgets/lnu_hover_navigation.dart`) shows
  icons only and expands on hover. A menu button at its top pins it open, so
  touch screens can also see the labels. Whole rows are clickable.
- `student_profile_page.dart` adds a student Profile screen (picture, name,
  student ID, program, year level, email, contact number, home address, date of
  birth, completion indicator), an editable form with validation and a success
  message, and a first-time setup preview reachable from the OTP preview screen.
  The photo picker (`file_picker`) only reads the image into memory. Edits live
  only in memory and reset on reload.
- Notifications have an "Unread only" filter, "Mark all as read", and an
  empty state. Loading buttons expose a screen-reader label.
- Widget tests also check profile screens at 320, 768, and 1280 widths.
- Settings (`lib/features/settings/presentation/settings_page.dart`, opened from
  the profile menu of both dashboards) covers text size, high contrast,
  larger touch targets, light/dark/
  system theme, notification preferences, privacy and account information,
  a placeholder change-password form, demo-only logout, language, help, and
  about. State lives in `lib/core/settings/app_settings.dart` and drives the
  theme (`lib/core/theme/app_theme.dart`, `LnuPalette` in `app_colors.dart`).
  Settings are in memory only and reset on reload. Language is a stored
  preference only; the interface text is not translated to Filipino yet.
- Widget tests check both dashboards and Settings with large text, dark mode,
  high contrast, and larger targets at 320, 768, and 1280 widths.

All destinations use fictional demo data and local-only UI state. There is no
backend, authentication, real OTP delivery, persistent storage, live messaging,
AI service, or emergency reporting.

Login, OTP, role selection, and student dashboard previews are local
presentation only. No OTP is sent, no account is authenticated, and dashboard
data is fictional. The guidance student directory and profile previews filter
local examples only and do not load or update real records. Assessment answers
stay in local widget state for the preview and are not submitted or saved.
Sample assessment screens do not generate validated psychological
interpretations. Messages can be added to the current in-memory preview thread
only; they are not sent or saved. Announcement drafts and publish states are
temporary UI state only; no announcements are persisted or distributed.
Notification read states only change in the current screen preview. Chatbot
messages and scripted replies exist only in the current screen state and are
not sent or saved. The chatbot is not an AI service, counselor, or emergency
channel. Emergency form details remain in the current screen state and are not
sent, received, or saved; the status preview explicitly indicates that no
report exists. The project does not connect to a backend, AI service, messaging
provider, or emergency-reporting service.

## Frontend validation

Run `flutter analyze` and `flutter test` to validate the Dart code and widget
flows, including 320-pixel compact phone layouts. Run `flutter build web` to
verify the Flutter Web target.
