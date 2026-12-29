---
name: trilium-meeting-notes
description: Import a day's meeting notes into Jordan's Trilium vault under that day's daily note. Pulls Google Meet calls, Gemini notes, and transcripts, writes one note per meeting, and fills in existing recorder notes (`#meetingRecording`) that have an empty body. Use when asked to import, sync, or summarize meeting notes into Trilium, or to update the meeting notes under a daily note.
---

# Trilium meeting notes

One run covers one **day** (Jordan's local time, America/Chicago). The output is one child note per meeting under that day's daily note, each with a summary and the conversation icon.

## Tools

- **Trilium**: the personal Executor (`mcp__executor__*`). Search `trilium` to get the paths and the `accountId`.
- **Google**: the work Executor (`mcp__executor_flo_v2__*`), app `google`. Fall back to the `gws` CLI if it is down.
- If the Executor tools are not loaded, find them with `tool_search` ("executor trilium"). Through codemode, unwrap results with `r.structuredContent ?? r`.
- Big results (transcripts, Gemini docs run 20–150 KB): let them spill to a file, cut filler lines ("Yeah.", "Mm-hmm."), and read every chunk before you summarize.

## 1. Pick the day

Use the date the user names. "Today" said after midnight usually means the day that just ended: check the time and confirm if unclear. Convert the day to a UTC window (CST = UTC−6, CDT = UTC−5).

## 2. Find the daily note and what is already there

- Search Trilium for `#dateNote=YYYY-MM-DD`. If the user gives a Trilium URL, the last ID in the `#root/...` path is the note ID.
- `get_note` and `get_subtree` on it. Existing meeting notes are its children.
- A note from the local recorder has the title `Meeting YYYY-MM-DD HH:MM`, the label `#meetingRecording`, often an empty body, and an attachment with role `transcript`. The attachment is JSON: `{startedAt, utterances: [{source, offsetMs, text, speaker?}]}`. `source: "microphone"` is Jordan, `"system"` is everyone else, numbered by `speaker`.

## 3. Collect the meetings from Google

Run these in one `execute` program:

1. `meet.conferenceRecords.list` with `filter: 'start_time>="<start>Z" AND start_time<"<end>Z"'`.
2. For each record: `participants.list` (names), `transcripts.list` (Docs ID), `recordings.list` (Drive file).
3. `calendar.calendars.calendarEventsList` on `primary` for the day, `singleEvents: true`. Match events to records by start time and Meet link. Event attachments carry the "Notes by Gemini" doc IDs and titles. Keep events Jordan **declined** (`responseStatus: "declined"`): they have no conference record, because Jordan did not join, but they can still have Gemini notes.
4. `drive.files.driveFilesList` with `q: "name contains 'Notes by Gemini' and modifiedTime > '<start>'"`, all drives. This catches notes missing from the calendar.
5. Read each Gemini doc with `drive.files.driveFilesExport` (`mimeType: text/plain`). The doc holds the Summary, Decisions, Next steps, Details, and the full transcript.

A transcript doc owned by someone else can return 404. Then use `transcripts.entries.list`, or the local recording if it covers the call.

## 4. Match meetings to notes

- A local recording and a Meet call that overlap in time are **one meeting**. Update the recorder note. Do not create a second note.
- A Meet call with no Gemini notes, transcript, or recording still gets a short **stub** note: times, people, and an empty Notes section. Calls in the same Meet room close together can share one stub.
- A **declined** meeting gets a note when it has Gemini notes. Take the start time from the Gemini doc name (`<Title> - YYYY/MM/DD HH:MM CST - Notes by Gemini`) and the people from the doc or the event attendees who accepted. The header says Jordan declined and did not attend. Leave out "What I said"; list items that name Jordan first. A declined meeting with no Gemini notes gets no note and no stub; a later run picks it up if notes appear.
- Done when every conference record, every recorder note, and every declined meeting with Gemini notes on that day maps to exactly one note.

### Re-runs (the same day can run more than once)

- A meeting already has a note when a child of the daily note titled `Meeting YYYY-MM-DD HH:MM - ...` starts within ~10 minutes of the Meet start time. Match on time, not on the topic text.
- A note with a full summary is done. Do not rewrite it, rename it, or create a second note for it.
- A **stub** (no Gemini notes, transcript, or recording at the time) gets a full summary when a source appears later. Keep its title time and its note ID.
- Skip a call that is still running, or that ended less than 30 minutes ago with no Gemini notes yet. The next run picks it up.
- Still set the icon label on every meeting note. Setting it again does nothing.

## 5. Write each summary

Title: `Meeting YYYY-MM-DD HH:MM - <Topic>`, using the local start time. For a recorder note, keep its time and add ` - <Topic>`.

Body (Markdown), in ASD-STE100 style: short sentences, one fact per bullet, easy to scan.

```markdown
> Google Meet: <start> – <end> CT. <Led by / People>.
> Gemini notes: <doc URL>  (and Recording / transcript links if present)

## TL;DR
## Decisions
## <Main points, grouped by topic>
## What I said        (only when Jordan spoke up in a meaningful way)
## Follow-ups / To do (checkboxes: - [ ] ...)
```

- Use Gemini's notes as the base. Check numbers and names against its transcript.
- From a local recording, name speakers only from context (someone addressed by name, an answer to a named question). Add a line saying the names may be wrong.
- Mark anything uncertain: numbers that look off, ticket IDs "as heard", partial coverage, such as a recording that started late.
- Keep the daily note body as it is. Only its child notes change.

## 6. Write to Trilium

- Show Jordan the plan: renames, bodies to fill, new notes, and labels. Then ask once to approve all writes. With `--yolo`, skip the question but still show the plan.
- In one `execute` program: `rename_note` and `set_note_content` for recorder notes, `create_note` (`type: "text"`) for new ones, and `set_attribute` with label `iconClass` = `bx bx-conversation` on **every** meeting note of the day.
- Each write stops with `approval-required`. Continue with `resume({requestId, response: {action: "accept", content: {}}})` in a loop until the status is `completed`.
- Done when `get_child_notes` on the daily note lists every planned note with the new title.

## 7. Report

List each note, whether it was updated or new, and its source: Gemini notes, local recording, or stub. Mark notes for declined meetings, and list declined meetings that had no Gemini notes. Then list everything you marked as uncertain and every source you could not read.
