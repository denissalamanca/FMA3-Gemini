#property script_show_inputs
#include <Fable/Brain2Stepper.mqh>

void OnStart() {
    int handle = FileOpen("test_data/master_inputs.csv", FILE_READ | FILE_CSV | FILE_ANSI, ',');
    if (handle == INVALID_HANDLE) return;

    CBrain2Stepper stepper;
    string syms[34];
    for (int i=0; i<34; i++) syms[i] = FileReadString(handle);

    while (!FileIsEnding(handle)) {
        long t = (long)StringToInteger(FileReadString(handle));
        double closes[34];
        bool has_bar[34];
        double vols[34];

        for (int i=0; i<34; i++) {
            closes[i] = StringToDouble(FileReadString(handle));
            has_bar[i] = (StringToInteger(FileReadString(handle)) == 1);
            vols[i] = StringToDouble(FileReadString(handle));
        }

        double out_pos[34];
        stepper.StepHour(t, 34, syms, closes, has_bar, vols, out_pos);

        if (t == 1764972000) { // 2025-12-05 22:00:00
            PrintFormat("2025-12-05 22:00:00 XAUUSD = %.6f", out_pos[32]);
        }
    }
    FileClose(handle);
}
