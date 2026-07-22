# EduMeet — Flutter/Dart Application

> **Flutter port of the EduMeet React web application.**
> A full-stack online learning platform supporting live WebRTC classrooms, recorded video lectures, PDF documents, course catalog, enrollment, and teacher tooling — all within a single Dart codebase targeting Android, iOS, and Web.

---

## Table of Contents

1. [Project Overview](#1-project-overview)
2. [Frontend Architecture](#2-frontend-architecture)
3. [Complete Screen Inventory](#3-complete-screen-inventory)
4. [Widget Inventory](#4-widget-inventory)
5. [User Flow Documentation](#5-user-flow-documentation)
6. [Component Library Audit](#6-component-library-audit)
7. [Responsive Design Audit](#7-responsive-design-audit)
8. [API Integration Audit](#8-api-integration-audit)
9. [State Management Audit](#9-state-management-audit)
10. [Folder Structure Documentation](#10-folder-structure-documentation)
11. [Design System Audit](#11-design-system-audit)
12. [Technical Debt Analysis](#12-technical-debt-analysis)
13. [Production Readiness Report](#13-production-readiness-report)
14. [Frontend Documentation Package](#14-frontend-documentation-package)
15. [Setup & Configuration](#15-setup--configuration)

---

## 1. Project Overview

### Application Purpose

EduMeet is a **full-featured online learning platform** that replicates and extends the functionality of a React/TypeScript web application into native Flutter. The platform enables teachers to create courses, upload multimedia content, and host live WebRTC-powered classrooms, while students can enroll, browse a course catalog, watch lectures, and participate in real-time sessions.

### Target Users

| User Type | Description |
|---|---|
| **Students** | Browse catalog, enroll in courses, watch recorded/live lectures, access PDF documents |
| **Teachers** | Create & manage courses, upload media, schedule and host live classrooms |
| **Admins** | Elevated teacher access (same `isTeacher` guard in router) |

### User Roles

Defined in [`lib/models/models.dart`](lib/models/models.dart):

```dart
enum Role { student, teacher, admin }
```

Role strings from the server: `'STUDENT'`, `'TEACHER'`, `'ADMIN'`.

### Core Business Objectives

1. **Democratize education** — Provide a unified platform for live and async learning.
2. **Monetisation** — Paid course enrollment via a checkout/confirm payment flow (price in INR paise).
3. **Engagement** — Real-time WebRTC classrooms with chat, reactions, hand-raise, screen share, and host moderation.
4. **Content Richness** — Support for recorded video, live streams, interactive sessions, and PDF/Office documents.

---

## 2. Frontend Architecture

### Architecture Pattern

The application follows a **layered architecture** inspired by the original React structure:

```
UI Layer (pages / widgets)
       │
Service Layer (api, auth_provider, courses_api, socket_service)
       │
Data Layer (models/models.dart)
       │
Config Layer (config.dart)
```

No complex patterns like BLoC, Clean Architecture, or Repository pattern are used. The approach is pragmatic and intentionally close to the original React structure, keeping a 1-to-1 conceptual mapping between TypeScript components and Dart widgets.

### State Management Approach

| Scope | Mechanism | Used For |
|---|---|---|
| **Global auth state** | `provider` `ChangeNotifier` (`AuthProvider`) | User session, login/logout, role-based routing |
| **Local screen state** | `StatefulWidget` + `setState` | Loading flags, form controllers, list data, UI toggles |
| **Real-time notifications** | Socket.IO `on()` listeners + `setState` | Notification bell count, toast triggers |
| **Toast/feedback** | Global `ChangeNotifier` singleton (`ToastController`) | App-wide success / error / info toasts |
| **Live classroom** | Monolithic `StatefulWidget` with `WidgetsBindingObserver` | WebRTC peer connections, chat, media state |

### Routing / Navigation Architecture

Routing is handled by **`go_router ^14.2.0`**, configured in [`lib/app.dart`](lib/app.dart):

```
GoRouter (initialLocation: '/')
│
├── /                      → LandingPage
├── /login                 → LoginPage
├── /signup                → SignupPage
├── /catalog               → CatalogPage
├── /courses/:id           → CourseDetailPage
├── /library               → LibraryPage  [auth required]
├── /lectures/:id          → LecturePlayerPage  [auth required]
├── /live/:lectureId       → LiveClassRoom  [auth required]
├── /notifications         → NotificationsPage  [auth required]
├── /teach                 → TeacherDashboard  [teacher/admin required]
├── /teach/courses/:id     → CourseEditorPage  [teacher/admin required]
└── * (error)              → NotFoundPage
```

**Route Guards** (implemented via `GoRouter.redirect`):
- `authRoutes` (`/library`, `/notifications`, `/lectures`, `/live`) → redirect to `/login?from=<path>` if not authenticated.
- `/teach` and `/teach/courses/:id` → redirect to `/login` if unauthenticated, to `/catalog` if authenticated but not teacher/admin.
- `/login`, `/signup` → redirect to `/catalog` if already authenticated.

The router uses `refreshListenable: auth` so navigation re-evaluates automatically on login/logout.

### Dependency Structure

```
main.dart
  └── Api.init() (SharedPreferences token restore)
  └── AuthProvider.bootstrap() (GET /auth/me)
  └── EduMeetApp (MaterialApp.router)
        └── GoRouter
        └── ToastHost (overlay wrapper)
        └── [Pages]
              └── [Widgets]
              └── [Services]
```

### Theme Architecture

Defined in [`lib/theme/app_theme.dart`](lib/theme/app_theme.dart):

- **`AppColors`** — Full color scale (brand/indigo 50–900, ink/slate 50–950, accent helpers).
- **`kBrandGradient`** — `LinearGradient` (135° indigo→violet→purple), used on CTAs, hero banners, avatar placeholders.
- **`AppShadows`** — `card`, `cardHover`, `glow` box shadow presets.
- **`AppRadius`** — `sm(8)`, `md(12)`, `lg(16)`, `xl(20)`, `xl2(24)`, `pill(999)` border radius constants.
- **`AppTheme.light`** — Material3 `ThemeData` using `GoogleFonts.interTextTheme`, brand color scheme, styled `InputDecorationTheme`.

### Design System Implementation

Colors, gradients, radii, and shadows are **centralized in `AppColors`/`AppShadows`/`AppRadius`** and consumed directly (not via `Theme.of(context)` extension). The brand gradient is reused for:
- Button primary variant
- Avatar / thumbnail placeholders
- Hero banners
- Navigation logo
- Shader-masked gradient text (landing headline, `EduMeet` logo, price display, 404 number)

---

## 3. Complete Screen Inventory

### 3.1 LandingPage

| Property | Value |
|---|---|
| **File** | [`lib/pages/landing_page.dart`](lib/pages/landing_page.dart) |
| **Route** | `/` |
| **Access** | Public |
| **Purpose** | Marketing hero page; entry point for unauthenticated users |
| **Widgets Used** | `AppScaffold`, `AuroraBackground`, `AppButton`, `_Feature` (local), `ShaderMask`, `Wrap` |
| **API Calls** | None (reads `AuthProvider` to conditionally show "Get Started Free") |
| **Navigation Destinations** | `/catalog` (Browse Catalog CTA), `/signup` (Get Started Free, guests only) |
| **Responsive** | `ConstrainedBox(maxWidth: 1080)` + `Wrap` for feature cards |
| **Animations** | `flutter_animate` `fadeIn` + `slideY` on headline, subtitle, CTAs, feature cards (staggered 0ms–400ms delays) |

### 3.2 LoginPage

| Property | Value |
|---|---|
| **File** | [`lib/pages/login_page.dart`](lib/pages/login_page.dart) |
| **Route** | `/login` |
| **Access** | Public (redirects to `/catalog` if already authenticated) |
| **Purpose** | Email/password authentication + demo account quick-fill |
| **Widgets Used** | `AppScaffold`, `AuroraBackground`, `AppInput` (email, password), `AppButton` (login, demo student, demo teacher) |
| **API Calls** | `POST /auth/login` (via `AuthProvider.login`) |
| **Navigation Destinations** | `/catalog` on success, `/signup` (link), `?from=` redirect support |
| **Local State** | `_email`, `_password` controllers; `_loading` bool |
| **Error Handling** | `ApiError` → `toast.error`, `SocketException` → friendly network message |

### 3.3 SignupPage

| Property | Value |
|---|---|
| **File** | [`lib/pages/signup_page.dart`](lib/pages/signup_page.dart) |
| **Route** | `/signup` |
| **Access** | Public (redirects to `/catalog` if already authenticated) |
| **Purpose** | Account creation with role selection (Learn / Teach) |
| **Widgets Used** | `AppScaffold`, `AuroraBackground`, `AppInput` (3 fields), `AppButton`, `_RoleOption` (local toggle) |
| **API Calls** | `POST /auth/signup` (via `AuthProvider.signup`) |
| **Navigation Destinations** | `/catalog` on success, `/login` (link) |
| **Local State** | `_name`, `_email`, `_password` controllers; `_role` (`Role.student`/`Role.teacher`); `_loading` bool |

### 3.4 CatalogPage

| Property | Value |
|---|---|
| **File** | [`lib/pages/catalog_page.dart`](lib/pages/catalog_page.dart) |
| **Route** | `/catalog` |
| **Access** | Public |
| **Purpose** | Browsable/searchable course catalog with category filter chips |
| **Widgets Used** | `AppScaffold`, `AppInput` (search), `ChoiceChip` (categories), `CourseCard`, `Skeleton`, `LayoutBuilder` |
| **API Calls** | `GET /courses?category=&search=` (via `CoursesApi.list`) |
| **Navigation Destinations** | `/courses/:id` on card tap |
| **Local State** | `_courses`, `_loading`, `_search`, `_category`, `_categories`, `_debounce` (350ms) |
| **Responsive** | `LayoutBuilder` → 1 col (<720px), 2 col (720–1100px), 3 col (>1100px) grid |

### 3.5 CourseDetailPage

| Property | Value |
|---|---|
| **File** | [`lib/pages/course_detail_page.dart`](lib/pages/course_detail_page.dart) |
| **Route** | `/courses/:id` |
| **Access** | Public (enrollment gated) |
| **Purpose** | Course hero, description, enrollment CTA, curriculum grouped by lecture type |
| **Widgets Used** | `AppScaffold`, `_Hero` (local), `AppBadge`, `Avatar`, `AppButton`, `Spinner`, `CachedNetworkImage`, `LayoutBuilder` |
| **API Calls** | `GET /courses/:id`, `POST /enrollments/checkout`, `POST /enrollments/confirm` |
| **Navigation Destinations** | `/live/:id` (live/stream lectures), `/lectures/:id` (recorded/doc), `_LectureListPage` (push via `Navigator`) |
| **Responsive** | Hero: `LayoutBuilder` → Row (>760px), Column (<760px). Curriculum cards: 2-col (>500px), 1-col |
| **Sub-pages** | `_LectureListPage` — filtered lecture list pushed via `Navigator.push` |

### 3.6 LecturePlayerPage

| Property | Value |
|---|---|
| **File** | [`lib/pages/lecture_player_page.dart`](lib/pages/lecture_player_page.dart) |
| **Route** | `/lectures/:id` |
| **Access** | Auth required |
| **Purpose** | Plays recorded/stream video (Chewie), renders PDF (PdfViewer), handles Office docs (url_launcher), file downloads |
| **Widgets Used** | `AppScaffold`, `Chewie`, `PdfViewer`, `AppButton`, `AppBadge`, `Spinner`, `_Playlist`, `_PlayerArea`, `_LockedView`, `_DocFallback`, `_FullscreenPdfPage` |
| **API Calls** | `GET /lectures/:id/access`, `GET /courses/:id`, `GET /lectures/proxy-pdf/document.pdf?url=` |
| **Navigation Destinations** | `/live/:id` (automatic redirect for live-type), `/lectures/:id` (playlist navigation using `pushReplacement`) |
| **Responsive** | `LayoutBuilder` → side-by-side player+playlist (>900px), stacked (<900px) |

### 3.7 LibraryPage

| Property | Value |
|---|---|
| **File** | [`lib/pages/library_page.dart`](lib/pages/library_page.dart) |
| **Route** | `/library` |
| **Access** | Auth required (student only via navbar) |
| **Purpose** | Shows enrolled courses with linear progress bars |
| **Widgets Used** | `AppScaffold`, `_EnrollmentCard`, `_EmptyLibrary`, `Avatar`, `AppButton`, `Spinner`, `LinearProgressIndicator` |
| **API Calls** | `GET /enrollments/library` (via `EnrollmentsApi.library`) |
| **Navigation Destinations** | `/courses/:id` on card tap |

### 3.8 NotificationsPage

| Property | Value |
|---|---|
| **File** | [`lib/pages/notifications_page.dart`](lib/pages/notifications_page.dart) |
| **Route** | `/notifications` |
| **Access** | Auth required |
| **Purpose** | Full notification list; mark read, mark all, clear all, navigate to linked lecture |
| **Widgets Used** | `AppScaffold`, `_NotificationTile`, `Spinner` |
| **API Calls** | `GET /notifications`, `POST /notifications/:id/read`, `POST /notifications/read-all`, `DELETE /notifications` |
| **Navigation Destinations** | `/live/:id` or `/lectures/:id` based on `LectureAccess.lecture.type` |

### 3.9 LiveClassRoom

| Property | Value |
|---|---|
| **File** | [`lib/pages/live_class_room.dart`](lib/pages/live_class_room.dart) — 3,465 lines |
| **Route** | `/live/:lectureId` |
| **Access** | Auth required |
| **Purpose** | Full WebRTC mesh classroom: video grid, chat, reactions, screen share, host controls |
| **Widgets Used** | `RTCVideoView`, `AppButton`, `Spinner`, custom overlay panels (chat, waiting room, reactions) |
| **API Calls** | `GET /lectures/:id/access`, `POST /lectures/:id/end` |
| **Socket Events** | 30+ socket events (see §8) |
| **Local State** | `_Status` enum, peer map, ICE candidate queue, media streams, chat messages, waiting room list |
| **Platform** | Android, iOS. Screen share uses `MethodChannel` (`ScreenShareService.kt` on Android) |

### 3.10 TeacherDashboard

| Property | Value |
|---|---|
| **File** | [`lib/pages/teacher/teacher_dashboard.dart`](lib/pages/teacher/teacher_dashboard.dart) |
| **Route** | `/teach` |
| **Access** | Teacher / Admin only |
| **Purpose** | Overview of teacher's courses with stat cards; create new course dialog |
| **Widgets Used** | `AppScaffold`, `_StatCard`, `_TeacherCourseRow`, `_CreateCourseDialog`, `AppButton`, `AppInput`, `AppBadge`, `Spinner` |
| **API Calls** | `GET /courses/mine/teaching`, `POST /courses` |
| **Navigation Destinations** | `/teach/courses/:id` |

### 3.11 CourseEditorPage

| Property | Value |
|---|---|
| **File** | [`lib/pages/teacher/course_editor_page.dart`](lib/pages/teacher/course_editor_page.dart) — 1,833 lines |
| **Route** | `/teach/courses/:id` |
| **Access** | Teacher / Admin only |
| **Purpose** | Edit course metadata, manage lectures (CRUD), go-live / end, upload media to Cloudinary |
| **Widgets Used** | `AppScaffold`, `_Card`, `_LectureManageRow`, `_LectureDialog`, `_TeacherLectureListPage`, `AppInput`, `AppButton`, `AppBadge`, `Spinner` |
| **API Calls** | `GET /courses/:id`, `PATCH /courses/:id`, `DELETE /courses/:id`, `POST /courses/:id/lectures`, `PATCH /lectures/:id`, `DELETE /lectures/:id`, `POST /lectures/:id/go-live`, `POST /lectures/:id/end`, `GET /cloudinary/signature` |
| **Navigation Destinations** | `/live/:id` (go live), `/teach` (delete course), back |

### 3.12 NotFoundPage

| Property | Value |
|---|---|
| **File** | [`lib/pages/not_found_page.dart`](lib/pages/not_found_page.dart) |
| **Route** | `GoRouter.errorBuilder` (catch-all) |
| **Access** | Public |
| **Purpose** | 404 error page with gradient "404" text |
| **Navigation Destinations** | `/` (Back home) |

---

## 4. Widget Inventory

### 4.1 AppButton

| Property | Detail |
|---|---|
| **File** | [`lib/widgets/app_button.dart`](lib/widgets/app_button.dart) |
| **Purpose** | Unified CTA button with variants, sizes, loading state, optional icon |
| **Props** | `child`, `onPressed`, `variant` (`primary`/`secondary`/`danger`/`ghost`), `size` (`sm`/`md`/`lg`), `loading`, `fullWidth`, `icon` |
| **Reusability** | **High** — used in every page and most dialogs |
| **Primary Variant** | Brand gradient fill + glow shadow |
| **Secondary Variant** | White background + border |
| **Danger Variant** | Red fill |
| **Ghost Variant** | Transparent |
| **Loading State** | Replaces icon with `Spinner`; disables with 0.6 opacity |

### 4.2 AppInput

| Property | Detail |
|---|---|
| **File** | [`lib/widgets/app_input.dart`](lib/widgets/app_input.dart) |
| **Purpose** | Labeled text field with consistent styling |
| **Props** | `label`, `hint`, `errorText`, `controller`, `obscureText`, `keyboardType`, `onChanged`, `onSubmitted`, `maxLines`, `prefix`, `suffix`, `enabled`, `initialValue` |
| **Reusability** | **High** — all forms across auth, teacher editor, dialogs |
| **Dependencies** | `AppTheme.inputDecorationTheme` |

### 4.3 AppBadge

| Property | Detail |
|---|---|
| **File** | [`lib/widgets/badge.dart`](lib/widgets/badge.dart) |
| **Purpose** | Small pill label for categories, levels, statuses |
| **Props** | `label`, `tone` (`brand`/`neutral`/`success`/`warning`/`danger`/`info`), `icon` |
| **Reusability** | **High** — course cards, course detail hero, lecture rows, teacher dashboard |

### 4.4 Avatar

| Property | Detail |
|---|---|
| **File** | [`lib/widgets/avatar.dart`](lib/widgets/avatar.dart) |
| **Purpose** | Circular avatar showing first-letter initial; uses `avatarColor` hex or falls back to brand gradient |
| **Props** | `name`, `avatarColor` (CSS hex string), `size` (default 40) |
| **Reusability** | **High** — navbar popup menu, course card, library card, hero |

### 4.5 Navbar + AppScaffold

| Property | Detail |
|---|---|
| **File** | [`lib/widgets/navbar.dart`](lib/widgets/navbar.dart) |
| **Purpose** | Top navigation bar + `AppScaffold` wrapper (Navbar + body column) |
| **Navbar Props** | Reads `AuthProvider` context; role-based nav links (Catalog / Library / Teach) |
| **AppScaffold Props** | `body`, `background` |
| **Sub-widgets** | `_NavLink`, `_AvatarMenu` (popup with user name/email, logout, library, notifications), `NotificationBell` |
| **Reusability** | **Very High** — wraps every page |

### 4.6 NotificationBell

| Property | Detail |
|---|---|
| **File** | [`lib/widgets/notification_bell.dart`](lib/widgets/notification_bell.dart) |
| **Purpose** | Bell icon with unread count badge; opens overlay dropdown panel; listens to Socket.IO events |
| **Features** | Live socket updates (`notification`, `notification-deleted`), scheduled reminder polling every 10s via `SharedPreferences`, mark-all-read, see-all navigation |
| **Panel** | `_NotificationPanel` overlay (max 6 items, 340px wide, 420px max height) |
| **Reusability** | **Medium** — only in `Navbar` |

### 4.7 CourseCard

| Property | Detail |
|---|---|
| **File** | [`lib/widgets/course_card.dart`](lib/widgets/course_card.dart) |
| **Purpose** | Course tile for the catalog grid — thumbnail, badges, title, instructor avatar, price, lesson count |
| **Props** | `course`, `onTap` |
| **Hover Effect** | `MouseRegion` → `AnimatedContainer` translateY(-4px) + enhanced shadow |
| **Thumbnail** | `CachedNetworkImage` with `_GradientPlaceholder` fallback (brand gradient + first letter) |
| **Reusability** | **Medium** — used only in `CatalogPage` |

### 4.8 AuroraBackground

| Property | Detail |
|---|---|
| **File** | [`lib/widgets/aurora_background.dart`](lib/widgets/aurora_background.dart) |
| **Purpose** | Animated floating radial gradient blobs (3 blobs: brand400, purple500, violet500) simulating CSS aurora effect |
| **Props** | `child` |
| **Animation** | `flutter_animate` `moveY` with `repeat(reverse: true)` on each blob (4s, 5s, 6s durations) |
| **Reusability** | **Low** — landing, login, signup pages only |

### 4.9 PdfViewer

| Property | Detail |
|---|---|
| **File** | [`lib/widgets/pdf_viewer.dart`](lib/widgets/pdf_viewer.dart) |
| **Purpose** | Fetches PDF bytes (with ngrok header) and renders with `pdfx` `PdfViewPinch` |
| **Props** | `url` |
| **Dependencies** | `pdfx`, `http` |
| **Reusability** | **Low** — `LecturePlayerPage` only |

### 4.10 Skeleton

| Property | Detail |
|---|---|
| **File** | [`lib/widgets/skeleton.dart`](lib/widgets/skeleton.dart) |
| **Purpose** | Animated shimmer loading placeholder |
| **Props** | `width`, `height` (default 16), `radius` |
| **Animation** | `AnimationController` 1400ms repeat; `LinearGradient` shift simulates shimmer |
| **Reusability** | **Medium** — `CatalogPage` loading grid only |

### 4.11 Spinner

| Property | Detail |
|---|---|
| **File** | [`lib/widgets/spinner.dart`](lib/widgets/spinner.dart) |
| **Purpose** | Thin `CircularProgressIndicator` wrapper with brand color default |
| **Props** | `size` (default 24), `color`, `strokeWidth` (default 3) |
| **Reusability** | **Very High** — all loading states across pages |

### 4.12 Toast System

| Property | Detail |
|---|---|
| **File** | [`lib/widgets/toast.dart`](lib/widgets/toast.dart) |
| **Purpose** | Global overlay toast notifications (success/error/info) with auto-dismiss (3800ms) |
| **API** | Singleton `toast` controller; `toast.success()`, `toast.error()`, `toast.info()` |
| **Rendering** | `ToastHost` wraps `MaterialApp.builder`; renders `_ToastCard` stack bottom-center |
| **Animation** | `flutter_animate` `fadeIn` (200ms) + `slideY` on each card |

---

## 5. User Flow Documentation

### 5.1 Student Flow

```
App Launch
    │
    ├─ Token exists? ──Yes──► GET /auth/me ──OK──► AuthProvider.user populated
    │                                        └─► Network fail: stay logged in (keep token)
    │
    ▼
LandingPage (/)
    │
    ├─ [Browse Catalog] ──────────────────────────────────────────────► CatalogPage (/catalog)
    │       │
    │       ├─ Search (debounced 350ms) + Category filter ──► re-fetch courses
    │       └─ Tap CourseCard ──────────────────────────────► CourseDetailPage (/courses/:id)
    │               │
    │               ├─ Not enrolled: [Enroll] ──► POST /enrollments/checkout ──► confirm ──► enrolled=true
    │               ├─ Enrolled: [Continue learning] ──► LecturePlayerPage (/lectures/:id)
    │               └─ Tap lecture category card ──► _LectureListPage (push)
    │                       └─ Tap lecture ──► LecturePlayerPage OR LiveClassRoom
    │
    ├─ [Get Started Free] / [Sign up] link ──────────────────────────► SignupPage (/signup)
    │       └─ Submit ──► POST /auth/signup ──► auto-login ──► CatalogPage
    │
    └─ [Log in] ─────────────────────────────────────────────────────► LoginPage (/login)
            └─ Submit ──► POST /auth/login ──► redirect to ?from or CatalogPage

Authenticated Student:
    │
    ├─ Navbar [Library] ──────────────────────────────────────────────► LibraryPage (/library)
    │       └─ Tap enrollment ──► CourseDetailPage
    │
    ├─ Navbar [Notification Bell] ─────────────────────────────────────► Dropdown panel (max 6)
    │       ├─ Tap item ──► mark read ──► navigate to /live/:id or /lectures/:id
    │       └─ [See all] ──────────────────────────────────────────────► NotificationsPage (/notifications)
    │
    └─ Avatar menu ──► Logout / Library / Notifications
```

### 5.2 Teacher Flow

```
Login (teacher role)
    │
    ├─ Navbar shows [Teach] instead of [Library]
    │
    └─ [Teach] ──────────────────────────────────────────────────────► TeacherDashboard (/teach)
            │
            ├─ Stat cards: Courses count, Students count, Lectures count
            ├─ [+ New course] ──► _CreateCourseDialog (title, category, level)
            │       └─ POST /courses ──► navigate to CourseEditorPage
            │
            └─ Tap course row ────────────────────────────────────────► CourseEditorPage (/teach/courses/:id)
                    │
                    ├─ [View mode] — lecture category cards
                    │       └─ Tap card ──► _TeacherLectureListPage (push)
                    │               └─ Per lecture: [Edit] [Go Live] [End] [Delete] [Join]
                    │
                    ├─ [Edit mode] (pencil icon)
                    │       ├─ Edit: title, subtitle, description, category, level, price, thumbnail URL
                    │       ├─ Upload thumbnail ──► FilePicker ──► Cloudinary chunked upload
                    │       ├─ Publish toggle
                    │       └─ [Save changes] ──► PATCH /courses/:id
                    │
                    ├─ [+ Add lecture] ──► _LectureDialog
                    │       ├─ Choose type: Recorded / Live / Stream / Document
                    │       ├─ Upload video / document to Cloudinary
                    │       ├─ Set scheduled time (for live/stream)
                    │       └─ POST /courses/:id/lectures
                    │
                    ├─ [Go Live] ──► POST /lectures/:id/go-live ──► LiveClassRoom (/live/:id)
                    └─ [Delete course] ──► confirmation dialog ──► DELETE /courses/:id ──► /teach
```

### 5.3 Live Classroom Flow

```
Navigate to /live/:lectureId
    │
    ├─ GET /lectures/:id/access ──────────────────────────────────────────────────────────────────────
    │
    ├─ Access denied ──► _Status.denied screen
    ├─ Session ended ──► _Status.ended screen
    │
    ├─ HOST (teacher), not yet live, before schedule ──► _Status.waiting_host
    │       └─ Prep view: camera preview, countdown timer, waiting room user list
    │               └─ [Go Live] ──► emit 'join-room' ──► _Status.live
    │
    ├─ STUDENT, interactive class, not yet admitted ──► _Status.waiting
    │       └─ Waiting room, countdown
    │               └─ socket 'user-admitted' ──► _Status.live
    │               └─ socket 'user-rejected' ──► _Status.denied
    │
    └─ LIVE (host or admitted student) ──► _Status.live
            │
            ├─ Gallery grid (all remote video tiles + local tile)
            ├─ Controls bar: mic, cam, flip camera, screen share, hand raise, reactions, chat, record, leave/end
            │
            ├─ HOST only:
            │       ├─ Waiting room admit/reject panel
            │       ├─ Participant list: mute/unmute, cam-off, kick
            │       ├─ Mute all / Unlock mics
            │       ├─ Toggle reactions
            │       └─ [End for all] ──► socket 'class-ended' ──► all leave
            │
            ├─ CHAT: realtime messages; private DMs; host can send to specific user
            ├─ REACTIONS: emoji float animations
            └─ LEAVE ──► cleanup ──► context.go('/catalog')
```

---

## 6. Component Library Audit

### Buttons

| Component | Variants | Usage Locations |
|---|---|---|
| `AppButton` (primary) | gradient + glow | All CTAs: enroll, login, signup, go live |
| `AppButton` (secondary) | white + border | "Continue learning", demo accounts, role toggle |
| `AppButton` (danger) | red fill | Delete confirmations, kick user |
| `AppButton` (ghost) | transparent | Minor actions |
| `TextButton` | Material default | Nav links, mark-read, cancel in dialogs |
| `FilledButton` | brand bg | Signup in navbar (unauthenticated) |
| `IconButton` | Material | Navbar actions, editor back/edit/delete, fullscreen PDF |

### Inputs

| Component | Props | Usage |
|---|---|---|
| `AppInput` | label, hint, error, prefix, suffix, maxLines | All forms: login, signup, catalog search, course editor, lecture dialog |
| `TextFormField` (internal) | all standard | Wrapped by `AppInput` |
| `DropdownButton` | level selector | Create course dialog, course editor |
| `Switch` | publish toggle | Course editor |
| `ChoiceChip` | selected color brand500 | Category filters in CatalogPage |

### Cards

| Component | Usage |
|---|---|
| `CourseCard` | Catalog grid |
| `_EnrollmentCard` | Library list |
| `_TeacherCourseRow` | Teacher dashboard course list |
| `_StatCard` | Teacher dashboard overview |
| `_Feature` (LandingPage) | Landing feature grid |
| `_Card` (CourseEditorPage) | Section card wrapper in editor |

### Dialogs / Modals

| Component | Trigger | Contents |
|---|---|---|
| `_CreateCourseDialog` | "+ New course" | Title, category, level |
| `_LectureDialog` | "+ Add lecture" / edit | Type, title, desc, video/doc upload, schedule |
| Delete confirmation dialogs | delete buttons | `AlertDialog` yes/cancel |
| `_NotificationPanel` | Notification bell | Overlay (not modal) |

### Navigation Elements

| Component | Details |
|---|---|
| `Navbar` | 64px fixed app bar, logo, nav links, bell, avatar menu, login/signup |
| `_NavLink` | Active/inactive text button with brand color active state |
| `_AvatarMenu` | `PopupMenuButton` with user info, library, notifications, logout |
| `_Playlist` | Side panel in `LecturePlayerPage` listing all course lectures |
| `AppScaffold` | `Scaffold` with `Navbar` + `SafeArea` body |

### Lists

| Component | Usage |
|---|---|
| `ListView.separated` | Notifications page, notification dropdown, lecture lists |
| `GridView.count` | Catalog page (responsive cols) |
| `Column` with loop | Library items, teacher course rows |

### Forms

| Location | Fields |
|---|---|
| Login | Email, password |
| Signup | Name, email, password, role selector |
| Create Course | Title, category, level dropdown |
| Course Editor | Title, subtitle, description, category, level, price, thumbnail URL, published switch |
| Lecture Dialog | Type, title, description, video/doc URL + upload, free preview, scheduled time |

### Badges

`AppBadge` — 6 tones: `brand` (indigo), `neutral` (slate), `success` (green), `warning` (amber), `danger` (red), `info` (violet). Used for course categories, difficulty levels, lecture type labels, published/draft status.

### Loaders

| Component | Usage |
|---|---|
| `Spinner` | Page-level loading (center), button loading state |
| `Skeleton` | Catalog grid placeholder tiles (shimmer animation) |
| `LinearProgressIndicator` | Enrollment progress in Library |
| `ChewieProgressColors` | Custom branded video seek bar |

### Toasts

`ToastController` singleton — `success` (green), `error` (red), `info` (brand indigo). Bottom-center overlay, 3800ms auto-dismiss, slide-up animation.

---

## 7. Responsive Design Audit

### Platform Support

| Platform | Supported | Notes |
|---|---|---|
| **Android** | ✅ Primary | Screen-share foreground service (`ScreenShareService.kt`) |
| **iOS** | ✅ Supported | Standard permissions in `Info.plist` |
| **Web** | ✅ Supported | `kIsWeb` check in `AppConfig`; HTTPS required for WebRTC |
| **Tablet** | ⚠️ Partial | Wide layouts kick in; no dedicated tablet layout |
| **Desktop** | ⚠️ Partial | Web build works on desktop browser; no native desktop target |

### Breakpoints (Actual Values Found in Code)

| Breakpoint | Used In | Behaviour |
|---|---|---|
| `< 500px` | CourseDetailPage, CourseEditorPage | Single-column curriculum cards |
| `> 500px` | Same | 2-column grid |
| `< 720px` | CatalogPage | 1-column grid |
| `720–1100px` | CatalogPage | 2-column grid |
| `> 1100px` | CatalogPage | 3-column grid |
| `< 760px` | CourseDetailPage Hero | Thumbnail stacks below info |
| `> 760px` | CourseDetailPage Hero | Side-by-side info + thumbnail |
| `< 900px` | LecturePlayerPage | Stacked player + playlist |
| `> 900px` | LecturePlayerPage | Side-by-side player (flex) + 320px playlist |

### LayoutBuilder Usage

`LayoutBuilder` is used in:
- `CatalogPage` — column count calculation
- `CourseDetailPage` — hero layout + curriculum grid
- `CourseEditorPage` — lecture category card grid
- `LecturePlayerPage` — player + playlist layout
- `LiveClassRoom` — gallery grid tile sizing

### MediaQuery Usage

- `ToastHost` — `MediaQuery.of(context).padding.bottom` to offset toast above system UI.
- No `MediaQuery.of(context).size.width` breakpoints used; all breakpoints are `LayoutBuilder`-based.

### Responsive Widgets

- `ConstrainedBox(maxWidth: ...)` — every page uses content max-width: 760–1120px.
- `Wrap` — landing feature cards, hero action buttons, sign-up role option row.
- `Expanded` / `Flexible` — all row-based layouts.
- `SingleChildScrollView` — all pages scroll freely.
- `GridView.count` — catalog grid.
- `ListView.separated` — notifications, lecture lists.

### Overflow Risks

- **Navbar horizontal scroll**: `SingleChildScrollView(scrollDirection: Axis.horizontal)` wraps the navbar row — prevents overflow but hides items on small screens.
- **Notification page `Expanded` inside `Column`**: `NotificationsPage` wraps the list in `Expanded` inside a non-`CustomScrollView` `Column`; may cause `RenderFlex` overflow on very small screens.
- **Fixed-width containers in auth pages**: `Container(width: 420)` / `Container(width: 440)` in login/signup are not bounded by a `ConstrainedBox` using `BoxConstraints.loose`, though `SingleChildScrollView` + `Center` mitigates this.
- **`_NotificationPanel` overlay fixed at 340px** — may overflow on screens narrower than 360px.
- **Live classroom controls bar** — dense icon row may overflow on very small phones in landscape.

---

## 8. API Integration Audit

### Base Configuration

Configured in [`lib/config.dart`](lib/config.dart):

```
API_BASE_URL (dart-define) → AppConfig.baseUrl
  └── REST: AppConfig.apiBase = baseUrl + '/api'
  └── Socket.IO: AppConfig.socketUrl = baseUrl
```

Default: ngrok URL for physical devices; `http://localhost:5000` for web.

### HTTP Client

[`lib/services/api.dart`](lib/services/api.dart) — `Api` static class:
- JWT stored in `SharedPreferences` under key `edumeet_token`
- Every request sends `Authorization: Bearer <token>` + `ngrok-skip-browser-warning: true`
- `204` / empty body → returns `null`
- `>= 400` → throws `ApiError(message, statusCode)`
- Methods: `Api.get`, `Api.post`, `Api.patch`, `Api.delete`

### REST Endpoints

| Service Class | Method | Endpoint | Description |
|---|---|---|---|
| `AuthProvider` | `POST` | `/auth/login` | Login, returns `{token, user}` |
| `AuthProvider` | `POST` | `/auth/signup` | Signup, returns `{token, user}` |
| `AuthProvider` | `GET` | `/auth/me` | Session restore |
| `CoursesApi` | `GET` | `/courses` | List courses (optional `category`, `search`) |
| `CoursesApi` | `GET` | `/courses/:id` | Course detail + `isEnrolled` |
| `CoursesApi` | `GET` | `/courses/mine/teaching` | Teacher's courses |
| `CoursesApi` | `GET` | `/courses/mine/students` | Teacher's students |
| `CoursesApi` | `POST` | `/courses` | Create course |
| `CoursesApi` | `PATCH` | `/courses/:id` | Update course |
| `CoursesApi` | `DELETE` | `/courses/:id` | Delete course |
| `CoursesApi` | `POST` | `/courses/:id/lectures` | Add lecture to course |
| `LecturesApi` | `GET` | `/lectures/:id/access` | Check access + `isHost` |
| `LecturesApi` | `PATCH` | `/lectures/:id` | Update lecture |
| `LecturesApi` | `DELETE` | `/lectures/:id` | Delete lecture |
| `LecturesApi` | `POST` | `/lectures/:id/go-live` | Start live session |
| `LecturesApi` | `POST` | `/lectures/:id/end` | End live session |
| `EnrollmentsApi` | `GET` | `/enrollments/library` | Student's enrolled courses + progress |
| `EnrollmentsApi` | `POST` | `/enrollments/checkout` | Begin enrollment |
| `EnrollmentsApi` | `POST` | `/enrollments/confirm` | Confirm payment |
| `NotificationsApi` | `GET` | `/notifications` | List + unread count |
| `NotificationsApi` | `POST` | `/notifications/:id/read` | Mark one read |
| `NotificationsApi` | `POST` | `/notifications/read-all` | Mark all read |
| `NotificationsApi` | `DELETE` | `/notifications` | Clear all |
| `CloudinaryApi` | `GET` | `/cloudinary/signature` | Signed upload params |

### Cloudinary Upload

[`lib/services/cloudinary_upload.dart`](lib/services/cloudinary_upload.dart) — chunked `http.MultipartRequest`:
- Chunk size: 10 MB
- Headers: `X-Unique-Upload-Id`, `Content-Range`
- Progress callback: `void Function(double progress)?`
- Used for: course thumbnails, lecture videos, lecture documents

### Socket.IO Events

[`lib/services/socket_service.dart`](lib/services/socket_service.dart) — singleton, JWT auth handshake:

| Direction | Event | Handler |
|---|---|---|
| **Emit** | `join-room` | Join WebRTC room |
| **Emit** | `join-waiting-room` | Student requests admission |
| **Emit** | `leave-waiting-room` | Leave waiting queue |
| **Emit** | `webrtc-offer` | Send SDP offer |
| **Emit** | `webrtc-answer` | Send SDP answer |
| **Emit** | `webrtc-candidate` | Send ICE candidate |
| **Emit** | `media-state` | Broadcast mic/cam/screen-share status |
| **Emit** | `chat-message` | Send chat message (supports private DMs) |
| **Emit** | `raise-hand` / `lower-hand` | Hand raise |
| **Emit** | `reaction` | Send emoji reaction |
| **Emit** | `admit-user` / `reject-user` | Host admission control |
| **Emit** | `kick-user` | Host kick participant |
| **Emit** | `mute-user` / `unmute-user` | Host per-user mute |
| **Emit** | `mute-all` / `unlock-mics` | Host global mute |
| **Emit** | `cams-off` | Host turn off all cameras |
| **Emit** | `toggle-reactions` | Host enable/disable reactions |
| **Emit** | `update-room-limits` | Host change room limits |
| **On** | `join-approved` | Transition to live state |
| **On** | `join-denied` | Show denial reason |
| **On** | `waiting-room` | Redirect to waiting |
| **On** | `waiting-room-update` | Update waiting room list |
| **On** | `user-connected` | New peer joined → create SDP offer |
| **On** | `user-disconnected` | Peer left → close peer connection |
| **On** | `webrtc-offer/answer/candidate` | WebRTC signaling |
| **On** | `media-state` | Update remote peer UI |
| **On** | `chat-history` / `chat-message` | Chat |
| **On** | `reaction` | Spawn float emoji |
| **On** | `hand-raised` / `hand-lowered` | Peer hand raise |
| **On** | `class-ended` | Host ended session |
| **On** | `user-kicked` | Self kicked |
| **On** | `force-mute` / `force-unmute` | Host muted self |
| **On** | `force-cam-off` | Host turned off camera |
| **On** | `notification` / `notification-deleted` | Real-time notification updates |
| **On** | `reactions-toggled` | Reactions enabled/disabled |
| **On** | `room-limits-updated` | Update participant limits |

### Error Handling Strategy

| Layer | Strategy |
|---|---|
| **HTTP** | `ApiError(message, status)` thrown; caught in UI with `on ApiError catch (e)` → `toast.error(e.message)` |
| **Network** | `SocketException` → friendly "Cannot reach server" toast |
| **Auth bootstrap** | 401/403 → clear token; other errors → keep token (offline resilience) |
| **Socket** | Individual event handlers are try/catch-free for fault tolerance |
| **Media** | Permission failure → `toast.error`; video/PDF load failure → error state widget |
| **Upload** | Status >= 400 → throws `Exception`; caught at call site |

---

## 9. State Management Audit

### Global State (`AuthProvider`)

```dart
class AuthProvider extends ChangeNotifier {
  User? _user;       // null = unauthenticated
  bool _loading;     // bootstrap in progress
  bool isAuthenticated;
}
```

- Provided at root via `ChangeNotifierProvider<AuthProvider>.value`
- `context.watch<AuthProvider>()` — Navbar, LandingPage
- `context.read<AuthProvider>()` — login/signup submit, logout, live classroom user ref

### Local State (per-page `StatefulWidget`)

Every page manages its own loading/data state:

| Page | Key State |
|---|---|
| `CatalogPage` | `_courses`, `_loading`, `_search`, `_category`, `_categories`, `Timer _debounce` |
| `CourseDetailPage` | `_course`, `_loading`, `_enrolled`, `_enrolling` |
| `LecturePlayerPage` | `_loading`, `_allowed`, `_lecture`, `_course`, `VideoPlayerController`, `ChewieController` |
| `LibraryPage` | `_items`, `_loading` |
| `NotificationsPage` | `_items`, `_loading` |
| `TeacherDashboard` | `_courses`, `_loading`, `_creating` |
| `CourseEditorPage` | `_course`, `_loading`, `_saving`, `_showingEdit`, `_uploadingThumb`, 6× `TextEditingController` |
| `LiveClassRoom` | `_Status`, `_peers` list, `_peerConns` map, `_messages`, `_waitingUsers`, media streams, 15+ control booleans |

### Toast State

Global singleton `ToastController extends ChangeNotifier` — list of `ToastItem`; auto-remove after duration. Rendered by `ToastHost` `AnimatedBuilder`.

### Data Synchronization

- **No shared course/lecture cache** — each page independently fetches from API on `initState`.
- **Push updates** — `NotificationBell` and `LiveClassRoom` receive real-time updates via Socket.IO.
- **Post-navigation refresh** — `CatalogPage` and `TeacherDashboard` call `_fetch()` / `_load()` after returning from detail/editor pages via `await context.push(...)`.

---

## 10. Folder Structure Documentation

```
edumeet/
│
├── pubspec.yaml                    # Dependencies + Flutter config
├── pubspec.lock                    # Resolved dependency tree
├── analysis_options.yaml           # Dart lint rules (flutter_lints)
│
├── lib/
│   ├── main.dart                   # Entry point: token restore + provider bootstrap + runApp
│   ├── app.dart                    # EduMeetApp: MaterialApp.router, GoRouter definition, route guards
│   ├── config.dart                 # AppConfig: baseUrl (dart-define / ngrok), apiBase, socketUrl
│   │
│   ├── models/
│   │   └── models.dart             # All domain models: User, Teacher, Course, Lecture, Enrollment,
│   │                               # AppNotification, CourseCount, CourseStudent; enums Role,
│   │                               # LectureType, LectureStatus; JSON factories; helpers
│   │
│   ├── services/
│   │   ├── api.dart                # Api HTTP client: JWT management, request(), get/post/patch/delete
│   │   ├── auth_provider.dart      # AuthProvider: ChangeNotifier, login, signup, logout, bootstrap
│   │   ├── courses_api.dart        # CoursesApi, LecturesApi, EnrollmentsApi, NotificationsApi,
│   │   │                           # CloudinaryApi + formatPrice() helper
│   │   ├── socket_service.dart     # Singleton Socket.IO client: getSocket(), refreshSocketAuth(),
│   │   │                           # disconnectSocket()
│   │   └── cloudinary_upload.dart  # Chunked Cloudinary multipart upload with progress callback
│   │
│   ├── theme/
│   │   └── app_theme.dart          # AppColors, kBrandGradient, AppShadows, AppRadius, AppTheme.light
│   │
│   ├── widgets/
│   │   ├── app_button.dart         # AppButton: variants, sizes, loading, icon
│   │   ├── app_input.dart          # AppInput: labeled TextFormField wrapper
│   │   ├── aurora_background.dart  # Animated aurora blob background
│   │   ├── avatar.dart             # Avatar: circular initial avatar with hex color / gradient
│   │   ├── badge.dart              # AppBadge: 6-tone pill label
│   │   ├── course_card.dart        # CourseCard: hover-animated catalog tile
│   │   ├── navbar.dart             # Navbar, AppScaffold, _NavLink, _AvatarMenu
│   │   ├── notification_bell.dart  # NotificationBell, _NotificationPanel, scheduled reminders
│   │   ├── pdf_viewer.dart         # PdfViewer: fetches + renders PDF via pdfx
│   │   ├── skeleton.dart           # Skeleton: shimmer loading placeholder
│   │   ├── spinner.dart            # Spinner: branded circular progress
│   │   └── toast.dart              # ToastController, ToastHost, _ToastCard
│   │
│   └── pages/
│       ├── landing_page.dart       # / — marketing hero
│       ├── login_page.dart         # /login — auth form + demo fill
│       ├── signup_page.dart        # /signup — registration + role picker
│       ├── catalog_page.dart       # /catalog — searchable course grid
│       ├── course_detail_page.dart # /courses/:id — detail + enrollment + curriculum
│       ├── lecture_player_page.dart# /lectures/:id — video / PDF / office player
│       ├── library_page.dart       # /library — enrolled courses + progress
│       ├── notifications_page.dart # /notifications — full notification list
│       ├── live_class_room.dart    # /live/:id — full WebRTC classroom (3,465 lines)
│       ├── not_found_page.dart     # * — 404 error page
│       └── teacher/
│           ├── teacher_dashboard.dart   # /teach — course management overview
│           └── course_editor_page.dart  # /teach/courses/:id — editor (1,833 lines)
│
├── android/
│   └── app/src/main/kotlin/com/example/edumeet/
│       └── ScreenShareService.kt   # Android foreground service for WebRTC screen capture
│
├── web/                            # Flutter web runner (auto-generated)
├── test/                           # Widget test scaffold (minimal)
└── flutter_01.png                  # Branding asset
```

### Module Relationships

```
app.dart ──depends on──► auth_provider (guards), all pages
main.dart ──depends on──► api (init), auth_provider (bootstrap), app.dart

Pages ──depend on──► widgets, services, models, theme
Widgets ──depend on──► theme, models (course_card, avatar, badge), services (notification_bell)
Services ──depend on──► api (base), models, config
auth_provider ──depends on──► api, socket_service, models
courses_api ──depends on──► api, models, intl
cloudinary_upload ──depends on──► http, courses_api (signature)
socket_service ──depends on──► api (token), config
```

---

## 11. Design System Audit

### Colors

**Brand (Indigo) Scale** — `AppColors.brand50` → `AppColors.brand900`

| Token | Hex | Usage |
|---|---|---|
| `brand50` | `#EEF2FF` | Badge background, unread notification tint |
| `brand100` | `#E0E7FF` | Pill border |
| `brand500` | `#6366F1` | Gradient start, progress bar |
| `brand600` | `#4F46E5` | Primary color, nav active, focused border |
| `brand700` | `#4338CA` | Badge text, selected role text |

**Ink (Slate) Scale** — `AppColors.ink50` → `AppColors.ink950`

| Token | Hex | Usage |
|---|---|---|
| `ink100` | `#F1F5F9` | Skeleton base, progress bg |
| `ink200` | `#E2E8F0` | Skeleton highlight |
| `ink300` | `#CBD5E1` | Disabled icons, border-light |
| `ink400` | `#94A3B8` | Placeholder text, secondary icons |
| `ink500` | `#64748B` | Subtitles, captions |
| `ink600` | `#475569` | Body text |
| `ink700` | `#334155` | Labels, headings-secondary |
| `ink800` | `#1E293B` | Dark backgrounds |
| `ink900` | `#0F172A` | Primary text |

**Accent Colors**

| Token | Hex | Usage |
|---|---|---|
| `violet500` | `#8B5CF6` | Gradient middle |
| `purple500` | `#A855F7` | Gradient end, aurora blob |
| `amber400/500` | `#FBBF24/F59E0B` | Warning tone |
| `green500` | `#22C55E` | Success toast icon |
| `red500` | `#EF4444` | Error, delete, LIVE badge, unread dot |
| `orange` | `#F97316` | (defined, not extensively used) |

**Surface Colors**

| Token | Hex | Usage |
|---|---|---|
| `canvas` | `#F6F7FB` | Scaffold background |
| `surface` | `#FFFFFF` | Cards, inputs, navbar |
| `line` | `#E8EBF2` | Dividers, borders |

### Typography

- **Font**: `Inter` (Google Fonts) applied globally via `GoogleFonts.interTextTheme`
- **Base color**: `AppColors.ink900`

| Scale | Size | Weight | Usage |
|---|---|---|---|
| Display / Hero | 44px | w900 | Landing headline |
| H1 | 28–30px | w800/w900 | Page titles, course title |
| H2 | 24px | w800 | Section headings, dialog titles |
| H3 | 17–18px | w700 | Card headings |
| Body | 14–16px | w400–w500 | General content |
| Caption | 11.5–13px | w500–w600 | Badges, metadata |
| Button text | 13–16px (size-dependent) | w600 | All buttons |

### Spacing System

No formal spacing token system — spacing is specified inline. Common values observed:

`4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24, 28, 30, 48, 56, 64` dp

Padding patterns:
- Card padding: `16–22`
- Page padding: `horizontal: 20, vertical: 28`
- Button padding: `sm(14×8)`, `md(18×12)`, `lg(24×15)`

### Elevation / Shadow System

```dart
AppShadows.card       // Subtle: 2px + 16px blur — resting cards
AppShadows.cardHover  // Lifted: 24px blur — hovered cards, auth modals
AppShadows.glow       // Glow: brand color 30px blur — primary buttons
```

### Border Radius System

```dart
AppRadius.sm   = 8   // Small elements: inputs in some places
AppRadius.md   = 12  // Buttons, most inputs, rounded badges
AppRadius.lg   = 16  // Cards, tiles
AppRadius.xl   = 20  // Feature cards, empty state containers
AppRadius.xl2  = 24  // Auth modal containers
AppRadius.pill = 999 // Badges, category chips, LIVE dot
```

### Icon System

Using **Material Icons** exclusively (`Icons.*` from Flutter SDK). No custom icon set or icon font. Key icons:
- `school_rounded` — App logo
- `notifications_none_rounded` — Notification bell
- `sensors_rounded` — Interactive sessions
- `podcasts_rounded` — Live streams
- `play_circle_fill_rounded` — Recorded video
- `description_rounded` — Documents

### Animation System

| Animation | Package | Usage |
|---|---|---|
| Entry animations (fadeIn, slideY, moveY) | `flutter_animate ^4.5.0` | Landing page stagger, toast slide-up, aurora blobs |
| Hover lift | `AnimatedContainer` | CourseCard (+translate Y) |
| Shimmer | `AnimationController` (manual) | Skeleton loader |
| Progress | `LinearProgressIndicator` | Library enrollment cards |
| Loading | `CircularProgressIndicator` | Spinner widget |

---

## 12. Technical Debt Analysis

### UI Inconsistencies

1. **Mixed layout approaches for dialogs**: `_CreateCourseDialog` uses `AlertDialog` with `AppButton` action; `_LectureDialog` likely uses `showDialog` but layout varies. No unified dialog component.
2. **Navbar horizontal scroll**: On narrow screens the navbar scrolls horizontally rather than collapsing to a hamburger menu. No mobile nav drawer.
3. **"LIVE" badge** in `CourseDetailPage._LectureListPage` is hand-coded as a `Container` with red background, not using `AppBadge`. Inconsistent with `BadgeTone.danger`.
4. **Inline `ShaderMask` + gradient text**: duplicated in `Navbar` (logo), `LandingPage` (headline), `CourseCard` (price), `NotFoundPage` (404). Could be a shared `GradientText` widget.
5. **`_GradientPlaceholder` duplicated**: In both `CourseCard` and `LibraryPage._EnrollmentCard`. Should be a shared widget.

### Repeated Code

1. **Course thumbnail fallback** — same gradient-initial pattern in `CourseCard._GradientPlaceholder`, `LibraryPage._EnrollmentCard`, `TeacherDashboard._TeacherCourseRow`, `CourseEditorPage`.
2. **`asMap()`/`asList()` helpers** — defined in `api.dart` but also used throughout services without re-exporting; works but imports coupling is implicit.
3. **Lecture type icon mapping** — the same `switch` on `LectureType` for icon selection appears in `LecturePlayerPage._Playlist`, `CourseEditorPage._LectureManageRow`, and `CourseDetailPage._LectureListPage`.
4. **"Back to catalog" fallback navigation** — scattered across `LecturePlayerPage`, `CourseDetailPage`, and `CourseEditorPage` with slightly different logic.
5. **Loading/error state pattern** — `if (_loading) Spinner else if (_data == null) ErrorWidget else _buildContent()` duplicated across 6 pages.

### Scalability Concerns

1. **`live_class_room.dart` (3,465 lines)** — Monolithic `StatefulWidget` mixing WebRTC signaling, media control, UI rendering, chat, moderation, and reactions. Should be split into: `WebRtcService`, `ChatManager`, `ModerationService`, and separate UI panels.
2. **`course_editor_page.dart` (1,833 lines)** — Similar monolith concern; the lecture CRUD dialog and lecture list management could be extracted.
3. **No course/lecture data cache** — Every navigation to `CourseDetailPage` triggers a fresh API call. A simple in-memory cache or `InheritedWidget` would improve UX.
4. **`AppConfig._ngrokUrl` hardcoded** — Developers must manually update the ngrok URL on every tunnel restart. Needs a proper dev environment config system.
5. **No pagination** — `CatalogPage` and `NotificationsApi.list()` load all records at once. Will not scale with large datasets.

### Architecture Issues

1. **No Repository pattern** — Service classes (`CoursesApi`, etc.) are called directly from page `setState` methods. Side effects make testing difficult.
2. **`socket_service.dart` global mutable singleton** — `io.Socket? _socket` as top-level variable; no dependency injection.
3. **`AuthProvider` directly calls socket** — Coupling between auth logic and WebSocket layer; logout calls `disconnectSocket()` directly.
4. **Route guards in `_buildRouter(auth)` function** — Router is re-built each time `EduMeetApp.build` runs (though it's cached). Should be `late final`.

### Responsiveness Issues

1. **No hamburger menu** — Navbar doesn't collapse on mobile; horizontal scroll is a workaround.
2. **Fixed-width auth modals** (`width: 420`, `width: 440`) — not `double.infinity` constrained; may cause horizontal overflow on phones < 420px without padding.
3. **`NotificationsPage` with `Expanded` in scrollable context** — Can cause `RenderFlex` assertion on small screens.
4. **`LiveClassRoom` video grid** — No minimum tile size enforcement; could collapse on very small screens with many peers.
5. **No `SafeArea` in standalone Scaffolds** — `_LectureListPage` and `_FullscreenPdfPage` use raw `Scaffold` without `SafeArea` for the body.

---

## 13. Production Readiness Report

| Category | Score | Notes |
|---|---|---|
| **UI Quality** | 7 / 10 | Consistent color system and branded components; inconsistencies in ad-hoc vs component usage |
| **UX Quality** | 7.5 / 10 | Good flows, debounce search, toast feedback, demo accounts; no skeleton on most pages, no error retry |
| **Responsiveness** | 6 / 10 | Good `LayoutBuilder` breakpoints; navbar mobile failure; no tablet-specific layouts |
| **Accessibility** | 4 / 10 | No semantic labels, no `Semantics` widgets, no keyboard navigation audit, no contrast audit |
| **Maintainability** | 5.5 / 10 | Good widget decomposition; two monolith files undermine this score |
| **Scalability** | 5 / 10 | No caching, no pagination, monolith live classroom, hardcoded config |
| **Code Organization** | 7 / 10 | Clear folder structure, consistent naming, good separation of services/models/pages/widgets |

### Priority Recommendations

1. 🔴 **Critical**: Extract `LiveClassRoom` into sub-services and panels.
2. 🔴 **Critical**: Add mobile navigation (hamburger / bottom nav bar).
3. 🟡 **High**: Add route-level error boundaries and retry buttons.
4. 🟡 **High**: Introduce a shared `GradientText` widget and course thumbnail placeholder.
5. 🟡 **High**: Add `Semantics` labels for accessibility.
6. 🟢 **Medium**: Implement a lightweight in-memory course cache.
7. 🟢 **Medium**: Add pagination to catalog and notifications.

---

## 14. Frontend Documentation Package

### Architecture Overview Diagram

```
┌─────────────────────────────────────────────────────────────┐
│                      EduMeet Flutter App                    │
├─────────────────────────────────────────────────────────────┤
│  Entry: main.dart                                           │
│  ├── Api.init()          (JWT from SharedPreferences)       │
│  └── AuthProvider.bootstrap()  (GET /auth/me)               │
├─────────────────────────────────────────────────────────────┤
│  App: app.dart (MaterialApp.router)                         │
│  ├── GoRouter (13 routes + error + redirect guards)         │
│  ├── AppTheme.light (Material3 + Inter + brand tokens)      │
│  └── ToastHost (global overlay)                             │
├─────────────────────────────────────────────────────────────┤
│  Pages (12 screens)                                         │
│  ├── Public: Landing, Login, Signup, Catalog                │
│  ├── Auth:   CourseDetail, Library, Notifications           │
│  │           LecturePlayer, LiveClassRoom                   │
│  ├── Teacher: TeacherDashboard, CourseEditor                │
│  └── Error:  NotFound                                       │
├─────────────────────────────────────────────────────────────┤
│  Widgets (12 reusable components)                           │
│  AppButton • AppInput • AppBadge • Avatar • CourseCard      │
│  Navbar/AppScaffold • NotificationBell • AuroraBackground   │
│  PdfViewer • Skeleton • Spinner • Toast                     │
├─────────────────────────────────────────────────────────────┤
│  Services                                                   │
│  ├── Api (HTTP: JWT, REST, error)                           │
│  ├── AuthProvider (ChangeNotifier)                          │
│  ├── CoursesApi / LecturesApi / EnrollmentsApi              │
│  ├── NotificationsApi / CloudinaryApi                       │
│  ├── SocketService (Socket.IO singleton)                    │
│  └── CloudinaryUpload (chunked multipart)                   │
├─────────────────────────────────────────────────────────────┤
│  Models (models.dart)                                       │
│  User • Course • Lecture • Enrollment • AppNotification     │
│  Teacher • CourseCount • CourseStudent                      │
│  Enums: Role • LectureType • LectureStatus                  │
├─────────────────────────────────────────────────────────────┤
│  Backend (unchanged from React version)                     │
│  Node/Express REST API  +  Socket.IO  +  Cloudinary         │
└─────────────────────────────────────────────────────────────┘
```

### Key Design Decisions

1. **Direct `AppColors.*` references** (not `Theme.of(context)`) — intentional for predictability and to avoid context propagation in deeply nested widgets.
2. **`go_router` over Navigator 2.0** — mirrors the React Router v6 paradigm closely; route guards are centralized.
3. **`provider` only at root** — only `AuthProvider` is globally provided. All other state is local (`setState`), keeping the component tree simple.
4. **Singleton toast** — matches React `useToast()` ergonomics; avoids `BuildContext` threading through the call stack.
5. **Chunked Cloudinary upload** — avoids memory and connection timeout issues for large video files.
6. **ngrok-skip header on all requests** — built into `Api._headers()` so developers don't have to remember per-request.

---

## 15. Setup & Configuration

### Prerequisites

- Flutter SDK `>=3.19.0`
- Dart SDK `>=3.3.0 <4.0.0`
- Running EduMeet Node/Express backend

### Quick Start

```bash
cd edumeet

# Generate platform directories if missing
flutter create .

# Install dependencies
flutter pub get

# Run (replace URL with your backend)
flutter run --dart-define=API_BASE_URL=https://your-server.example.com
```

### Configuration

| Variable | Default | Description |
|---|---|---|
| `API_BASE_URL` | ngrok URL / `localhost:5000` | Backend origin (no trailing slash) |

Update `_ngrokUrl` in [`lib/config.dart`](lib/config.dart) when the ngrok tunnel changes.

### Required Platform Permissions

**Android** (`android/app/src/main/AndroidManifest.xml`):
```xml
<uses-permission android:name="android.permission.CAMERA"/>
<uses-permission android:name="android.permission.RECORD_AUDIO"/>
<uses-permission android:name="android.permission.INTERNET"/>
<uses-permission android:name="android.permission.FOREGROUND_SERVICE"/>
<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
```

**iOS** (`ios/Runner/Info.plist`):
```xml
<key>NSCameraUsageDescription</key>
<string>Camera required for live classrooms</string>
<key>NSMicrophoneUsageDescription</key>
<string>Microphone required for live classrooms</string>
```

**Web**: Must be served over HTTPS or `localhost` for WebRTC APIs.

### Key Dependencies

| Package | Version | Purpose |
|---|---|---|
| `provider` | `^6.1.2` | Global auth state |
| `go_router` | `^14.2.0` | Navigation + route guards |
| `http` | `^1.2.2` | REST API client |
| `shared_preferences` | `^2.3.2` | JWT token persistence |
| `socket_io_client` | `^2.0.3+1` | Real-time WebSocket |
| `flutter_webrtc` | `^1.5.2` | WebRTC peer connections |
| `permission_handler` | `^11.3.1` | Camera / mic permissions |
| `video_player` | `^2.9.1` | Video playback |
| `chewie` | `^1.8.5` | Video player UI controls |
| `pdfx` | `^2.6.0` | In-app PDF rendering |
| `cached_network_image` | `^3.4.1` | Cached course thumbnails |
| `file_picker` | `^8.1.2` | Media upload file selection |
| `cloudinary_upload` (custom) | — | Chunked upload to Cloudinary |
| `google_fonts` | `^6.2.1` | Inter typeface |
| `flutter_animate` | `^4.5.0` | Entry animations, aurora |
| `intl` | `^0.19.0` | INR price formatting |
| `url_launcher` | `^6.3.0` | Office doc / file download |
| `saver_gallery` | `^3.0.6` | Save recordings to gallery |
| `path_provider` | `^2.1.0` | Recording temp file path |

---

## 16. WebRTC Call Recording & Cloudinary Upload Fix (July 2026)

### Issue & Diagnosis

A critical bug where call recordings resulted in 0-byte (empty) files was investigated and diagnosed:
1. **Microphone Lock**: On Android, the microphone hardware is restricted to a single capture session. Since the active WebRTC call already owns the microphone lock, initializing `MediaRecorder` with audio input (`RecorderAudioChannel.INPUT`) fails to capture audio. This causes the underlying `MediaMuxer` to stall indefinitely while waiting for headers, resulting in a `0-byte` file.
2. **Camera Track Cessation**: Disabling the camera track stops frame flow immediately, preventing the recorder from receiving frames.

### Solution Implemented

1. **Diagnostic Logs**: Added robust diagnostic logging to track stream/track state (kind, enabled, muted), permissions, platform info, and file sizes immediately after stopping and after a 1.5s flush delay.
2. **Unsigned Cloudinary Upload**: Implemented a progress-aware unsigned upload pipeline via the `http` package (`uploadFileToCloudinaryUnsigned` and `ProgressMultipartRequest`). The recording is uploaded directly to `https://api.cloudinary.com/v1_1/<cloud_name>/video/upload` using an unsigned upload preset (`edumeet_preset`).
3. **Empty File Rejection**: The upload process explicitly checks and rejects any 0-byte recording attempts to prevent empty file metadata from being registered in the backend.

---

*This documentation was updated in July 2026 following a deep diagnostic audit and repair of the call recording and Cloudinary upload pipelines.*