//+------------------------------------------------------------------+
//|                                                  TestMeanRev.mq5 |
//|                                   FableMultiAssets3 MQL5 Library |
//+------------------------------------------------------------------+
#property strict

#include "../Include/Fable/MeanRev.mqh"

void OnStart()
{
    Print("Starting MeanRev Parity Test...");
    
    string input_file = "meanrev_inputs.csv";
    string output_file = "meanrev_actual.csv";
    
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
    
    // Read header (7 columns: timestamp, close_fx, day_valid_fx, vol_fx, close_idx, day_valid_idx, vol_idx)
    FileReadString(handle_in);
    FileReadString(handle_in);
    FileReadString(handle_in);
    FileReadString(handle_in);
    FileReadString(handle_in);
    FileReadString(handle_in);
    FileReadString(handle_in);
    
    // Write header
    FileWrite(handle_out, "timestamp,actual_pos_fx,actual_pos_idx");
    
    CMeanRevFXStepper stepper_fx;
    CMeanRevIndexStepper stepper_idx;
    
    int count = 0;
    
    while(!FileIsEnding(handle_in)) {
        string ts_str = FileReadString(handle_in);
        if (ts_str == "") break;
        
        string close_fx_str = FileReadString(handle_in);
        string valid_fx_str = FileReadString(handle_in);
        string vol_fx_str = FileReadString(handle_in);
        
        string close_idx_str = FileReadString(handle_in);
        string valid_idx_str = FileReadString(handle_in);
        string vol_idx_str = FileReadString(handle_in);
        
        long ts = StringToInteger(ts_str);
        
        double close_fx = (close_fx_str == "nan") ? EMPTY_VALUE : StringToDouble(close_fx_str);
        bool day_valid_fx = (StringToInteger(valid_fx_str) == 1);
        double vol_fx = (vol_fx_str == "nan") ? EMPTY_VALUE : StringToDouble(vol_fx_str);
        
        double close_idx = (close_idx_str == "nan") ? EMPTY_VALUE : StringToDouble(close_idx_str);
        bool day_valid_idx = (StringToInteger(valid_idx_str) == 1);
        double vol_idx = (vol_idx_str == "nan") ? EMPTY_VALUE : StringToDouble(vol_idx_str);
        
        double pos_fx = stepper_fx.StepHour(ts, close_fx, day_valid_fx, vol_fx);
        double pos_idx = stepper_idx.StepHour(ts, close_idx, day_valid_idx, vol_idx);
        
        FileWrite(handle_out, ts_str + "," + DoubleToString(pos_fx, 8) + "," + DoubleToString(pos_idx, 8));
        
        count++;
    }
    
    FileClose(handle_in);
    FileClose(handle_out);
    
    Print("Processed ", count, " lines. Exported actuals to: ", output_file);
}
