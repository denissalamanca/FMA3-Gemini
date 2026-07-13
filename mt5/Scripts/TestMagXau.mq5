//+------------------------------------------------------------------+
//|                                                   TestMagXau.mq5 |
//|                                   FableMultiAssets3 MQL5 Library |
//+------------------------------------------------------------------+
#property strict

#include "../Include/Fable/MagXau.mqh"

void OnStart()
{
    Print("Starting MagXau Parity Test...");
    
    string input_file = "mag_inputs.csv";
    string output_file = "mag_actual.csv";
    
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
    
    FileReadString(handle_in);
    FileReadString(handle_in);
    FileReadString(handle_in);
    
    FileWrite(handle_out, "timestamp,actual_pos");
    
    CMagXauSymStepper stepper;
    
    int count = 0;
    string last_date_str = "";
    
    while(!FileIsEnding(handle_in)) {
        string ts_str = FileReadString(handle_in);
        if (ts_str == "") break;
        
        string close_str = FileReadString(handle_in);
        string valid_str = FileReadString(handle_in);
        
        long ts = StringToInteger(ts_str);
        double close = (close_str == "nan") ? EMPTY_VALUE : StringToDouble(close_str);
        bool day_valid = (StringToInteger(valid_str) == 1);
        
        long day_seconds = ts - (ts % 86400);
        string current_date_str = IntegerToString(day_seconds);
        
        bool is_new_day = false;
        if (last_date_str != "" && current_date_str != last_date_str) {
            is_new_day = true;
        }
        
        double pos = stepper.StepHour(ts, close, day_valid, is_new_day);
        
        FileWrite(handle_out, ts_str + "," + DoubleToString(pos, 8));
        
        last_date_str = current_date_str;
        count++;
    }
    
    FileClose(handle_in);
    FileClose(handle_out);
    
    Print("Processed ", count, " lines. Exported actuals to: ", output_file);
}
