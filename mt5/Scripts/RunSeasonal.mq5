//+------------------------------------------------------------------+
//|                                                 TestSeasonal.mq5 |
//|                                   FableMultiAssets3 MQL5 Library |
//+------------------------------------------------------------------+
#property strict

#include <Fable\Seasonal.mqh>

void OnStart() {
    Print("Starting Seasonal Parity Test...");
    
    string inputs_path = "seasonal_inputs.csv";
    string actual_path = "seasonal_actual.csv";
    
    int in_file = FileOpen(inputs_path, FILE_READ | FILE_CSV | FILE_ANSI | FILE_COMMON, ',');
    if (in_file == INVALID_HANDLE) {
        Print("Failed to open inputs file");
        return;
    }
    
    int out_file = FileOpen(actual_path, FILE_WRITE | FILE_CSV | FILE_ANSI | FILE_COMMON, ',');
    if (out_file == INVALID_HANDLE) {
        Print("Failed to open output file");
        FileClose(in_file);
        return;
    }
    
    // Write header
    FileWrite(out_file, "timestamp", "actual_pos");
    
    // Read header of input
    FileReadString(in_file); // timestamp
    FileReadString(in_file); // close
    
    CSeasonalSymStepper stepper;
    
    int count = 0;
    while (!FileIsEnding(in_file)) {
        string ts_str = FileReadString(in_file);
        string close_str = FileReadString(in_file);
        
        if (ts_str == "") break;
        
        long ts = StringToInteger(ts_str);
        double close = (close_str == "nan") ? EMPTY_VALUE : StringToDouble(close_str);
        
        double pos = stepper.StepHour((datetime)ts, close);
        
        FileWrite(out_file, IntegerToString(ts), DoubleToString(pos, 8));
        count++;
    }
    
    FileClose(in_file);
    FileClose(out_file);
    
    Print("Processed ", count, " lines. Exported actuals to: ", actual_path);
}
