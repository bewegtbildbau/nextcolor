# Development notes

## Code layout

    lib/
      config/      build mode (local or Firebase) and app setup
      constants/   field names, collection names, defaults
      data/        storage backends: Firestore and local JSON files
      models/      data structures and their logic
      providers/   app state (sessions, activities, locations, user, ...)
      screens/     full screens
      widgets/     reusable widgets and dialogs
      utils/       helpers (files, dates, ...)
    assets/catalog/  shared activities and locations for local mode

Run the checks with `flutter analyze` and `flutter test`.

## Where presets come from (public, user, previous)

(previous is everything in past sessions / recent is all previous with time filter)

- we have three states [location, activity, workout, exercise, field, board] can come from:
    - [PREVIOUS] (previous true): from previous saved session
    - [USER] (public false): from saved presets
    - [PUBLIC] (public true): from public presets

- flows:
    - loading from PUBLIC
        - shows with PUBLIC icon
        - workout can get saved as USER with everything under it
            - special new STAR BUTTON
    - loading from USER
        - shows with USER icon
            - this has TWO states
                - full STAR
                    - already saved like shown
                - not full STAR
                    - for a workout that has changes made to it
        - can get saved as PENDING (location/workout)
    - loading from PREVIOUS
        - shows with PREVIOUS icon
        - can get saved as USER
        - can get saved as PENDING (location/workout)

## Converting screen recordings to GIF

    ffmpeg -i session_stats.gif -vf "fps=8,scale=600:-1:flags=lanczos,split[s0][s1];[s0]palettegen=max_colors=64[p];[s1][p]paletteuse=dither=bayer" output.gif

