//+------------------------------------------------------------------+
//|                                                   TestCrisis.mq5 |
//|                                   FableMultiAssets3 MQL5 Library |
//+------------------------------------------------------------------+
#property strict

#include "../Include/Fable/Crisis.mqh"

void OnStart()
{
    Print("Starting Crisis Parity Test...");
    
    string input_file = "crisis_inputs.csv";
    string output_file = "crisis_actual.csv";
    
    int handle_in = FileOpen(input_file, FILE_READ|FILE_CSV|FILE_ANSI|FILE_COMMON, ',');
    if(handle_in == INVALID_HANDLE) {
        Print("Failed to open input file! Error: ", GetLastError());
        return;
    }
    
    int handle_out = FileOpen(output_file, FILE_WRITE|FILE_CSV|FILE_ANSI|FILE_COMMON, ',');
    if(handle_out == INVALID_HANDLE) {
        Print("Failed to open output file! Error: ", GetLastError());
        FileClose(handle_in);
        return;
    }
    
    // Read header (12 columns: timestamp, day_valid, 10x closes)
    for (int i = 0; i < 12; i++) {
        FileReadString(handle_in);
    }
    
    // Write header
    FileWrite(handle_out, "timestamp,actual_XAUUSD,actual_AUDJPY,actual_NZDJPY,actual_CADJPY");
    
    CCrisisStepper stepper;
    
    int count = 0;
    double closes[10];
    double out_pos[4];
    
    while(!FileIsEnding(handle_in)) {
        string ts_str = FileReadString(handle_in);
        if (ts_str == "") break;
        
        string valid_str = FileReadString(handle_in); // Skip day_valid
        
        for (int i = 0; i < 10; i++) {
            string close_str = FileReadString(handle_in);
            closes[i] = (close_str == "nan" || close_str == "") ? EMPTY_VALUE : StringToDouble(close_str);
        }
        
        long ts = StringToInteger(ts_str);
        
        stepper.StepHour(ts, closes, out_pos);
        
        string out_str = ts_str;
        for (int i = 0; i < 4; i++) {
            out_str += "," + DoubleToString(out_pos[i], 8);
        }
        
        FileWrite(handle_out, out_str);
        count++;
    }
    
    FileClose(handle_in);
    FileClose(handle_out);
    
    Print("Processed ", count, " lines. Exported actuals to: ", output_file);
}
