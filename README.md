/*BUS VALIDATOR SYSTEM*\
Аддон Bus Validator System - добавляет автоматическую систему для оплаты проезда пассажирами. Аппарат для оплаты проезда крепится на поручень. Для использования валидатора нужно использовать транспортную или банковскую карточку, приложите карту к экрану. При успешной оплате проезда появится надпись "Проезд оплачен" и стоимость проезда, при не удачной оплате проезда появится надпись "Ошибка проезд не оплачен". При не удачной оплате приложите карту еще раз или воспользуйтесь другим способом оплаты проезда.

Взаимодействие с валидатором в Garry's Mod:
- Установите валидатор на троллейбусе.
- Возьмите транспортную карту, подойдите к валидатору и нажимайте кнопку "E", до успешной оплаты проезда.

Реализована синхронизация с выбранными маршрутами.

Модели валидаторов:
-AQSI_CUBE
-BM20

Весь добавленный транспорт находится по пути sv.db > svas_agreelist

Для управления таблицами [*.db] рекомендуется использовать программное обеспечение SQLite.

## Validator system overhaul (branch `feat/validator-system-overhaul`)

- Validator models are created as child props of the configured vehicle and use vehicle-local position and angles.
- The tool provides a model preview and numeric position/rotation editing.
- Each validator records its creator. By default, only that creator can edit or delete it.
- The creator can independently grant or revoke edit and delete permissions by SteamID. Server-side checks remain authoritative; only the creator can delegate or revoke these rights.
- Placement data and permissions are stored in SQLite. Map-created vehicles are restored by map name and `MapCreationID`.
- For Trolleybus System vehicles, the integration checks `vehicle:GetSystem("AccumulatorBattery"):IsActive()`; validator models are hidden while the accumulator is inactive and shown when it is active.
- Vehicle classes still need to be registered with `ulx addvalidatorvehicle`.

### Persistence limitation

Dynamically spawned vehicles generally do not have a stable map creation ID. The current storage layer deliberately refuses persistent placement on those entities instead of associating data with an entity index that can point to a different vehicle after a restart. A stable vehicle identifier must be supplied by the vehicle addon (or its own save/restore mechanism) before persistent placement can safely support those vehicles.

### Validation status

This branch has been updated through the GitHub API. It still requires in-game Garry's Mod testing for stool UI behavior, model parenting, SQLite restore, permission edge cases, and battery state transitions.
