//+------------------------------------------------------------------+
//|                                                   TestBrain2.mq5 |
//|                                   FableMultiAssets3 MQL5 Library |
//+------------------------------------------------------------------+
#property strict
#property script_show_inputs

#include "../Include/Fable/Brain2Stepper.mqh"

void OnStart() {
    Print("Starting Master Brain2 Parity Test...");
    
    int file_handle = FileOpen("master_inputs.csv", FILE_READ | FILE_CSV | FILE_ANSI | FILE_COMMON, ',');
    if(file_handle == INVALID_HANDLE) {
        Print("Failed to open master_inputs.csv! Error: ", GetLastError());
        return;
    }
    
    int out_handle = FileOpen("master_actual.csv", FILE_WRITE | FILE_CSV | FILE_ANSI | FILE_COMMON, ',');
    if(out_handle == INVALID_HANDLE) {
        Print("Failed to open master_actual.csv for writing! Error: ", GetLastError());
        FileClose(file_handle);
        return;
    }
    
    // Skip header
    while(!FileIsLineEnding(file_handle)) FileReadString(file_handle);
    
    CBrain2Stepper* stepper = new CBrain2Stepper();
    
    int lines = 0;
    int num_symbols = 37;
    string sym_names[];
    ArrayResize(sym_names, num_symbols);
    sym_names[0] = "AUDCAD";
    sym_names[1] = "AUDJPY";
    sym_names[2] = "AUDNZD";
    sym_names[3] = "AUDUSD";
    sym_names[4] = "CADCHF";
    sym_names[5] = "CADJPY";
    sym_names[6] = "EURCAD";
    sym_names[7] = "EURCHF";
    sym_names[8] = "EURGBP";
    sym_names[9] = "EURJPY";
    sym_names[10] = "EURNOK";
    sym_names[11] = "EURNZD";
    sym_names[12] = "EURSEK";
    sym_names[13] = "EURUSD";
    sym_names[14] = "GBPJPY";
    sym_names[15] = "GBPUSD";
    sym_names[16] = "NZDCAD";
    sym_names[17] = "NZDJPY";
    sym_names[18] = "NZDUSD";
    sym_names[19] = "USDCHF";
    sym_names[20] = "USDJPY";
    sym_names[21] = "BTCUSD";
    sym_names[22] = "ETHUSD";
    sym_names[23] = "SOLUSD";
    sym_names[24] = "XRPUSD";
    sym_names[25] = "DAX";
    sym_names[26] = "JP225";
    sym_names[27] = "UK100";
    sym_names[28] = "US30";
    sym_names[29] = "USA500";
    sym_names[30] = "USTEC";
    sym_names[31] = "XAGUSD";
    sym_names[32] = "XAUUSD";
    sym_names[33] = "XBRUSD";
    sym_names[34] = "XNGUSD";
    sym_names[35] = "XPTUSD";
    sym_names[36] = "XTIUSD";
    
    double sym_closes[];
    ArrayResize(sym_closes, num_symbols);
    bool sym_has_bar[];
    bool sym_day_valid[];
    ArrayResize(sym_has_bar, num_symbols);
    ArrayResize(sym_day_valid, num_symbols);
    double sym_vols[];
    ArrayResize(sym_vols, num_symbols);
    double out_positions[];
    ArrayResize(out_positions, num_symbols);
    
    // Write header for output
    FileWriteString(out_handle, "timestamp");
    for(int i = 0; i < num_symbols; i++) {
        FileWriteString(out_handle, "," + sym_names[i]);
    }
    FileWriteString(out_handle, "\n");
    
    while(!FileIsEnding(file_handle)) {
        string ts_str = FileReadString(file_handle);
        if(ts_str == "") break;
        
        long ts = StringToInteger(ts_str);
        datetime t = (datetime)ts;
        
        for(int i = 0; i < num_symbols; i++) {
            string c_str = FileReadString(file_handle);
            string h_str = FileReadString(file_handle);
            string v_str = FileReadString(file_handle);
            string d_str = FileReadString(file_handle);
            
            if (c_str == "nan") {
                sym_closes[i] = EMPTY_VALUE;
            } else {
                sym_closes[i] = StringToDouble(c_str);
            }
            sym_has_bar[i] = (StringToInteger(h_str) == 1);
            sym_day_valid[i] = (StringToInteger(d_str) == 1);
            
            if (v_str == "nan") {
                sym_vols[i] = EMPTY_VALUE;
            } else {
                sym_vols[i] = StringToDouble(v_str);
            }
        }
        
        stepper.StepHour(t, num_symbols, sym_names, sym_closes, sym_has_bar, sym_day_valid, sym_vols, out_positions);
        
        FileWriteString(out_handle, IntegerToString(ts));
        for(int i = 0; i < num_symbols; i++) {
            FileWriteString(out_handle, "," + DoubleToString(out_positions[i], 8));
        }
        FileWriteString(out_handle, "\n");
        
        lines++;
        if (lines % 10000 == 0) {
            Print("Processed ", lines, " lines...");
            FileFlush(out_handle);
            Sleep(1);
        }
    }
    
    FileClose(file_handle);
    FileClose(out_handle);
    delete stepper;
    
    Print("Processed ", lines, " lines. Exported actuals to: master_actual.csv");
}
