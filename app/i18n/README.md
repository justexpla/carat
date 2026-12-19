# Translations

`carat_<language>.ts` — translations of the interface (Qt Linguist format); `carat_en.ts` holds only
the English plural forms. The texts themselves are the English ones in the sources (`qsTr`, `tr`).

- **Update after changing texts:** `cmake --build <build dir> --target update_translations`
  adds new texts to every file and marks the changed ones as unfinished.
- **A new language:** add its code to `I18N_TRANSLATED_LANGUAGES` in the root `CMakeLists.txt`,
  run `update_translations`, translate the new `carat_<code>.ts` in Qt Linguist (or any editor).
  It appears in Settings → General → Language by itself.
