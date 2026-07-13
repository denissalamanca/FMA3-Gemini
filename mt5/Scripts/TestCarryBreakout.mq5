//+------------------------------------------------------------------+
//|                                           TestCarryBreakout.mq5 |
//|                                   FableMultiAssets3 MQL5 Library |
//+------------------------------------------------------------------+
#property strict

#include "../Include/Fable/CarryBreakout.mqh"

void OnStart()
{
    Print("Starting CarryBreakout Parity Test...");
    
    string input_file = "carry_breakout_inputs.csv";
    string output_file = "carry_breakout_actual.csv";
    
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
    
    // Read header (3 columns: timestamp, close, has_bar)
    FileReadString(handle_in);
    FileReadString(handle_in);
    FileReadString(handle_in);
    // Write header
    FileWrite(handle_out, "timestamp,actual_pos");
    
    CCarryBreakoutSymStepper stepper;
    
    int count = 0;
    
    while(!FileIsEnding(handle_in)) {
        string ts_str = FileReadString(handle_in);
        if (ts_str == "") break;
        
        string close_str = FileReadString(handle_in);
        string valid_str = FileReadString(handle_in);
        
        long ts = StringToInteger(ts_str);
        double close = (close_str == "nan") ? EMPTY_VALUE : StringToDouble(close_str);
        bool has_bar = (StringToInteger(valid_str) == 1);
        
        double pos = stepper.StepHour(ts, close, has_bar);
        
        FileWrite(handle_out, ts_str + "," + DoubleToString(pos, 8));
        count++;
    }
    
    FileClose(handle_in);
    FileClose(handle_out);
    
    Print("Processed ", count, " lines. Exported actuals to: ", output_file);
}
