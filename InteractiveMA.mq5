//+------------------------------------------------------------------+
//|                                                      RiapMA.mq5  |
//|                                           Signup Expert co. ltd. |
//|                                      https://signupexpert.co.th/ |
//+------------------------------------------------------------------+
#property copyright "Signup Expert co. ltd."
#property link      "https://signupexpert.co.th/"
#property version   "1.00"
#property description "High Performance Moving Average with Interactive UI for MT5"

#property strict
#property indicator_chart_window
#property indicator_buffers 1
#property indicator_plots 1
#property indicator_color1 clrSkyBlue
#property indicator_width1 3

// Plot settings
#property indicator_label1 "RiapMA"
#property indicator_type1 DRAW_LINE
#property indicator_style1 STYLE_SOLID

// Constants
#define DEFAULT_LENGTH 14
#define MIN_LENGTH 3
#define MAX_LENGTH_DEFAULT 100
#define KEY_DELETE 46
#define KEY_D 68
#define KEY_A 65
#define KEY_W 87
#define UI_BUTTON_HEIGHT 32
#define UI_PANEL_WIDTH 160
#define UI_PANEL_HEIGHT 29
#define SETTINGS_FILE "RiapMA_Settings.txt"

enum line_style_type
{
   solid = 0,                       // Solid
   dash = 1,                        // Dash
   dot = 2,                         // Dot
   dashdot = 3,                     // Dash Dot
   dashdotdot = 4                   // Dash Dot Dot
};

enum ma_method_type
{
   mode_sma = 0,                    // Simple Moving Average (SMA)
   mode_ema = 1,                    // Exponential Moving Average (EMA)
   mode_smma = 2,                   // Smoothed Moving Average (SMMA)
   mode_lwma = 3,                   // Linear Weighted Moving Average (LWMA)
};

enum corner_type
{
   corner_left_upper = 0,           // Top Left
   corner_right_upper = 1,          // Top Right
   corner_left_lower = 2,           // Bottom Left
   corner_right_lower = 3           // Bottom Right
};

// Input parameters
input group "Moving Average Settings"
input ma_method_type InpMAMethod = mode_sma;      // Moving Average Type
input string InpMAHelp = "※Moving Average type can be changed with W key";
input int InpMaxLength = MAX_LENGTH_DEFAULT;      // Max Period for Moving Average
input string InpPeriodHelp = "※Moving Average period can be adjusted with A/D keys";

input group "Line Display Settings"
input line_style_type InpLineStyle = solid;       // Line Style
input color InpLineColor = clrSkyBlue;            // Line Color
input int InpLineWidth = 2;                       // Line Thickness

input group "Display Range Settings"
input int InpDisplayWeeks = 1;                    // Display Range (weeks)
input string InpDisplayHelp = "※Higher values will increase processing load";

input group "UI Settings"
input corner_type InpPanelPosition = corner_right_lower;  // Panel Display Position
input int InpFontSize = 11;                       // Font Size
input string InpFontHelp = "※6-7 recommended for high DPI environments";

// Global variables
int g_length = DEFAULT_LENGTH;
int g_calculated_length = 0;
int g_panel_x = 5;
int g_panel_y = 75;
string g_ma_title = "SMA";
ma_method_type g_ma_method;
bool g_ui_created = false;
bool g_recalc_needed = false;

// UI position control variables
int g_display_position;
int g_x_distance, g_y_distance;
long g_visible_time = OBJ_PERIOD_M1 | OBJ_PERIOD_M5 | OBJ_PERIOD_M15 | OBJ_PERIOD_M30 | OBJ_PERIOD_H1 | OBJ_PERIOD_H4 | OBJ_PERIOD_D1;

// Indicator buffer and calculation variables
double g_ma_buffer[];
double g_ema_factor = 0.0;
double g_smma_sum = 0.0;
int g_smma_count = 0;

//+------------------------------------------------------------------+
//| Custom indicator initialization function                        |
//+------------------------------------------------------------------+
int OnInit()
{
   // Initialize parameters
   g_ma_method = InpMAMethod;
   
   // Set MA method title
   SetMATitle();
   
   // Load settings from file
   LoadSettings();
   
   // Setup indicator buffer
   SetIndexBuffer(0, g_ma_buffer, INDICATOR_DATA);
   PlotIndexSetInteger(0, PLOT_DRAW_TYPE, DRAW_LINE);
   PlotIndexSetInteger(0, PLOT_LINE_STYLE, GetLineStyle());
   PlotIndexSetInteger(0, PLOT_LINE_WIDTH, InpLineWidth);
   PlotIndexSetInteger(0, PLOT_LINE_COLOR, InpLineColor);
   PlotIndexSetString(0, PLOT_LABEL, "RiapMA(" + (string)g_length + ")");
   
   // Initialize calculation variables
   InitializeCalculation();
   
   // Set panel position
   SetPanelPosition();
   
   // Create UI with delay
   EventSetTimer(1);
   
   // Print shortcut keys information to Expert log
   PrintShortcutKeys();
   
   return(INIT_SUCCEEDED);
}

//+------------------------------------------------------------------+
//| Custom indicator iteration function                             |
//+------------------------------------------------------------------+
int OnCalculate(const int rates_total,
                const int prev_calculated,
                const datetime &time[],
                const double &open[],
                const double &high[],
                const double &low[],
                const double &close[],
                const long &tick_volume[],
                const long &volume[],
                const int &spread[])
{
   if(rates_total < g_length)
      return(0);
   
   // Determine calculation range
   int start_pos = prev_calculated;
   
   // Check if we need to recalculate everything
   if(g_calculated_length != g_length || g_recalc_needed || prev_calculated == 0)
   {
      start_pos = 0;
      InitializeCalculation();
      g_calculated_length = g_length;
      g_recalc_needed = false;
   }
   
   // Calculate MA directly for maximum speed
   CalculateMADirect(rates_total, start_pos, close);
   
   return(rates_total);
}

//+------------------------------------------------------------------+
//| Timer function                                                  |
//+------------------------------------------------------------------+
void OnTimer()
{
   // Create UI if not created yet
   if(!g_ui_created)
   {
      CreateUI();
      g_ui_created = true;
   }
   
   // Kill timer after UI creation
   EventKillTimer();
}

//+------------------------------------------------------------------+
//| Deinitialization function                                       |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   // Kill timer
   EventKillTimer();
   
   // Save settings only when necessary
   if(ShouldSaveSettings(reason))
   {
      SaveSettings();
   }
   
   // Clean up UI elements
   CleanupUI();
}

//+------------------------------------------------------------------+
//| Chart event handler function                                    |
//+------------------------------------------------------------------+
void OnChartEvent(const int id,
                  const long &lparam,
                  const double &dparam,
                  const string &sparam)
{
   // Update panel position if UI exists
   if(g_ui_created)
   {
      UpdatePanelPosition();
   }
   
   // Control object selection
   ControlObjectSelection();
   
   // Event handling
   switch(id)
   {
      case CHARTEVENT_OBJECT_CLICK:
         HandleObjectClick(sparam);
         break;
         
      case CHARTEVENT_KEYDOWN:
         HandleKeyDown((int)lparam);
         break;
         
      case CHARTEVENT_OBJECT_DRAG:
         HandleObjectDrag(sparam);
         break;
   }
}

//+------------------------------------------------------------------+
//| Private functions                                               |
//+------------------------------------------------------------------+

// Initialize calculation variables
void InitializeCalculation()
{
   // Calculate EMA factor
   g_ema_factor = 2.0 / (g_length + 1.0);
   
   // Reset SMMA variables
   g_smma_sum = 0.0;
   g_smma_count = 0;
   
   // Clear buffer values
   ArrayInitialize(g_ma_buffer, EMPTY_VALUE);
}

// Direct MA calculation for maximum speed
void CalculateMADirect(int rates_total, int start_pos, const double &close[])
{
   switch(g_ma_method)
   {
      case mode_sma:
         CalculateSMA(rates_total, start_pos, close);
         break;
      case mode_ema:
         CalculateEMA(rates_total, start_pos, close);
         break;
      case mode_smma:
         CalculateSMMA(rates_total, start_pos, close);
         break;
      case mode_lwma:
         CalculateLWMA(rates_total, start_pos, close);
         break;
   }
}

// Calculate Simple Moving Average
void CalculateSMA(int rates_total, int start_pos, const double &close[])
{
   int begin_pos = (start_pos < g_length) ? g_length - 1 : start_pos;
   
   for(int i = begin_pos; i < rates_total; i++)
   {
      double sum = 0.0;
      for(int j = 0; j < g_length; j++)
      {
         sum += close[i - j];
      }
      g_ma_buffer[i] = sum / g_length;
   }
}

// Calculate Exponential Moving Average
void CalculateEMA(int rates_total, int start_pos, const double &close[])
{
   int begin_pos = (start_pos < g_length) ? g_length - 1 : start_pos;
   
   // Initialize first EMA value if needed
   if(start_pos == 0)
   {
      double sum = 0.0;
      for(int j = 0; j < g_length; j++)
      {
         sum += close[g_length - 1 - j];
      }
      g_ma_buffer[g_length - 1] = sum / g_length;
      begin_pos = g_length;
   }
   
   for(int i = begin_pos; i < rates_total; i++)
   {
      g_ma_buffer[i] = g_ema_factor * close[i] + (1.0 - g_ema_factor) * g_ma_buffer[i - 1];
   }
}

// Calculate Smoothed Moving Average
void CalculateSMMA(int rates_total, int start_pos, const double &close[])
{
   int begin_pos = (start_pos < g_length) ? g_length - 1 : start_pos;
   
   // Initialize first SMMA value if needed
   if(start_pos == 0)
   {
      double sum = 0.0;
      for(int j = 0; j < g_length; j++)
      {
         sum += close[g_length - 1 - j];
      }
      g_ma_buffer[g_length - 1] = sum / g_length;
      begin_pos = g_length;
   }
   
   for(int i = begin_pos; i < rates_total; i++)
   {
      g_ma_buffer[i] = (g_ma_buffer[i - 1] * (g_length - 1) + close[i]) / g_length;
   }
}

// Calculate Linear Weighted Moving Average
void CalculateLWMA(int rates_total, int start_pos, const double &close[])
{
   int begin_pos = (start_pos < g_length) ? g_length - 1 : start_pos;
   double weight_sum = g_length * (g_length + 1) / 2.0;
   
   for(int i = begin_pos; i < rates_total; i++)
   {
      double sum = 0.0;
      for(int j = 0; j < g_length; j++)
      {
         sum += close[i - j] * (g_length - j);
      }
      g_ma_buffer[i] = sum / weight_sum;
   }
}

// Get line style
ENUM_LINE_STYLE GetLineStyle()
{
   switch(InpLineStyle)
   {
      case solid:     return STYLE_SOLID;
      case dash:      return STYLE_DASH;
      case dot:       return STYLE_DOT;
      case dashdot:   return STYLE_DASHDOT;
      case dashdotdot: return STYLE_DASHDOTDOT;
      default:        return STYLE_SOLID;
   }
}

// Set MA method title
void SetMATitle()
{
   switch(g_ma_method)
   {
      case mode_sma:  g_ma_title = "SMA";  break;
      case mode_ema:  g_ma_title = "EMA";  break;
      case mode_smma: g_ma_title = "SMMA"; break;
      case mode_lwma: g_ma_title = "LWMA"; break;
   }
}

// Set panel position
void SetPanelPosition()
{
   g_display_position = (int)InpPanelPosition;
   
   switch(g_display_position)
   {
      case 0: // Top Left
         g_panel_x = 5;
         g_panel_y = 95;
         g_x_distance = -1;
         g_y_distance = -1;
         break;
      case 1: // Top Right  
         g_panel_x = 166;
         g_panel_y = 25;
         g_x_distance = 1;
         g_y_distance = -1;
         break;
      case 2: // Bottom Left
         g_panel_x = 5;
         g_panel_y = 75;
         g_x_distance = -1;
         g_y_distance = 1;
         break;
      case 3: // Bottom Right
         g_panel_x = 166;
         g_panel_y = 75;
         g_x_distance = 1;
         g_y_distance = 1;
         break;
   }
}

// Load settings from file
void LoadSettings()
{
   int file_handle = FileOpen(SETTINGS_FILE, FILE_READ|FILE_TXT|FILE_COMMON);
   if(file_handle != INVALID_HANDLE)
   {
      if(!FileIsEnding(file_handle))
      {
         string length_str = FileReadString(file_handle);
         int loaded_length = (int)StringToInteger(length_str);
         if(loaded_length >= MIN_LENGTH && loaded_length <= InpMaxLength)
         {
            g_length = loaded_length;
         }
      }
      FileClose(file_handle);
   }
   FileDelete(SETTINGS_FILE, FILE_COMMON);
}

// Save settings to file
void SaveSettings()
{
   int file_handle = FileOpen(SETTINGS_FILE, FILE_WRITE|FILE_TXT|FILE_COMMON);
   if(file_handle != INVALID_HANDLE)
   {
      FileWriteString(file_handle, (string)g_length);
      FileClose(file_handle);
   }
}

// Check if settings should be saved
bool ShouldSaveSettings(int reason)
{
   return (reason == REASON_REMOVE || 
           reason == REASON_RECOMPILE || 
           reason == REASON_PARAMETERS || 
           reason == REASON_CLOSE);
}

// Print shortcut keys information
void PrintShortcutKeys()
{
   Print("=== RiapMA Shortcut Keys ===");
   Print("W key: Change MA Method (SMA → EMA → SMMA → LWMA)");
   Print("D key: Increase MA Period (+1)");
   Print("A key: Decrease MA Period (-1)");
   Print("DELETE key: Reset UI Panel");
   Print("============================");
}

// Change MA method (optimized for instant response)
void ChangeMAMethod()
{
   // Cycle through MA methods
   int current_method = (int)g_ma_method;
   current_method = (current_method + 1) % 4;
   g_ma_method = (ma_method_type)current_method;
   
   // Update title
   SetMATitle();
   if(ObjectFind(0, "Sma_MAbTn") >= 0)
   {
      ObjectSetString(0, "Sma_MAbTn", OBJPROP_TEXT, g_ma_title);
   }
   
   // Update plot label
   PlotIndexSetString(0, PLOT_LABEL, "RiapMA(" + (string)g_length + ")");
   
   // Force immediate recalculation
   g_recalc_needed = true;
   ChartRedraw();
}

// Adjust MA period (optimized for instant response)
void AdjustLength(int direction)
{
   int new_length = g_length + direction;
   if(new_length >= MIN_LENGTH && new_length <= InpMaxLength)
   {
      g_length = new_length;
      if(ObjectFind(0, "Smadata_MAbTn") >= 0)
      {
         ObjectSetString(0, "Smadata_MAbTn", OBJPROP_TEXT, "MA" + (string)g_length);
      }
      
      // Update plot label
      PlotIndexSetString(0, PLOT_LABEL, "RiapMA(" + (string)g_length + ")");
      
      // Force immediate recalculation
      g_recalc_needed = true;
      ChartRedraw();
   }
}

// Create UI
void CreateUI()
{
   CreateMainPanel();
   CreateUIElements();
}

// Create main panel
void CreateMainPanel()
{
   CreateButton("panelma_MAbTn", "RiapMA", g_panel_x, g_panel_y, UI_PANEL_WIDTH, UI_BUTTON_HEIGHT);
   ObjectSetInteger(0, "panelma_MAbTn", OBJPROP_STATE, false);
   ObjectSetInteger(0, "panelma_MAbTn", OBJPROP_SELECTABLE, true);
   ObjectSetInteger(0, "panelma_MAbTn", OBJPROP_SELECTED, true);
   ObjectSetInteger(0, "panelma_MAbTn", OBJPROP_BGCOLOR, C'29,17,12');
   ObjectSetInteger(0, "panelma_MAbTn", OBJPROP_COLOR, clrWhite);
   ObjectSetInteger(0, "panelma_MAbTn", OBJPROP_BORDER_COLOR, clrWhite);
   ObjectSetInteger(0, "panelma_MAbTn", OBJPROP_ZORDER, 1);
   ObjectSetString(0, "panelma_MAbTn", OBJPROP_FONT, "Segoe UI");
   ObjectSetInteger(0, "panelma_MAbTn", OBJPROP_FONTSIZE, InpFontSize);
}

// Create UI elements
void CreateUIElements()
{
   if(g_ui_created)
      UpdatePanelPosition();
   
   // Create background rectangle
   CreateRect("body_ReCt", g_panel_x + (g_x_distance * 4), g_panel_y + (g_y_distance * 4), 168, 75);
   
   // Create method button
   CreateMethodButton();
   
   // Create data button
   CreateDataButton();
}

// Create method button
void CreateMethodButton()
{
   CreateButton("Sma_MAbTn", g_ma_title, g_panel_x, g_panel_y, UI_PANEL_WIDTH, UI_BUTTON_HEIGHT);
   ObjectSetInteger(0, "Sma_MAbTn", OBJPROP_STATE, false);
   ObjectSetInteger(0, "Sma_MAbTn", OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, "Sma_MAbTn", OBJPROP_SELECTED, false);
   ObjectSetInteger(0, "Sma_MAbTn", OBJPROP_BGCOLOR, C'29,17,12');
   ObjectSetInteger(0, "Sma_MAbTn", OBJPROP_COLOR, clrWhite);
   ObjectSetInteger(0, "Sma_MAbTn", OBJPROP_BORDER_COLOR, clrWhite);
   ObjectSetInteger(0, "Sma_MAbTn", OBJPROP_ZORDER, 0);
   ObjectSetString(0, "Sma_MAbTn", OBJPROP_FONT, "Segoe UI");
   ObjectSetInteger(0, "Sma_MAbTn", OBJPROP_FONTSIZE, InpFontSize);
}

// Create data button
void CreateDataButton()
{
   CreateButton("Smadata_MAbTn", "MA" + (string)g_length, g_panel_x, g_panel_y - (g_y_distance * 34), UI_PANEL_WIDTH, UI_BUTTON_HEIGHT);
   ObjectSetInteger(0, "Smadata_MAbTn", OBJPROP_STATE, false);
   ObjectSetString(0, "Smadata_MAbTn", OBJPROP_FONT, "Segoe UI");
   ObjectSetInteger(0, "Smadata_MAbTn", OBJPROP_FONTSIZE, InpFontSize);
   ObjectSetInteger(0, "Smadata_MAbTn", OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, "Smadata_MAbTn", OBJPROP_SELECTED, false);
   ObjectSetInteger(0, "Smadata_MAbTn", OBJPROP_COLOR, C'80,80,80');
   ObjectSetInteger(0, "Smadata_MAbTn", OBJPROP_BGCOLOR, C'248,248,248');
   ObjectSetInteger(0, "Smadata_MAbTn", OBJPROP_BORDER_COLOR, C'169,169,169');
   ObjectSetInteger(0, "Smadata_MAbTn", OBJPROP_ZORDER, 0);
}

// Update panel position
void UpdatePanelPosition()
{
   if(ObjectFind(0, "panelma_MAbTn") >= 0)
   {
      g_panel_y = (int)ObjectGetInteger(0, "panelma_MAbTn", OBJPROP_YDISTANCE);
      g_panel_x = (int)ObjectGetInteger(0, "panelma_MAbTn", OBJPROP_XDISTANCE);
   }
}

// Control object selection
void ControlObjectSelection()
{
   for(int i = ObjectsTotal(0) - 1; i >= 0; i--)
   {
      string obj_name = ObjectName(0, i);
      if(StringFind(obj_name, "MAbTn") != -1 && StringFind(obj_name, "panelma") != 0)
      {
         ObjectSetInteger(0, obj_name, OBJPROP_SELECTABLE, false);
         ObjectSetInteger(0, obj_name, OBJPROP_SELECTED, false);
         ObjectSetInteger(0, obj_name, OBJPROP_STATE, false);
      }
   }
}

// Handle object click
void HandleObjectClick(string object_name)
{
   if(object_name == "panelma_MAbTn")
   {
      RefreshUI();
   }
}

// Handle keyboard input
void HandleKeyDown(int key_code)
{
   switch(key_code)
   {
      case KEY_DELETE:
         ResetUI();
         break;
         
      case KEY_D:
         AdjustLength(1);
         break;
         
      case KEY_A:
         AdjustLength(-1);
         break;
         
      case KEY_W:
         ChangeMAMethod();
         break;
   }
}

// Handle object drag
void HandleObjectDrag(string object_name)
{
   if(object_name == "panelma_MAbTn")
   {
      UpdatePanelPosition();
      SyncUIPositions();
   }
}

// Refresh UI
void RefreshUI()
{
   CleanupSubObjects();
   CreateUIElements();
}

// Reset UI
void ResetUI()
{
   UpdatePanelPosition();
   CleanupAllObjects();
   CreateUI();
}

// Sync UI positions
void SyncUIPositions()
{
   if(ObjectFind(0, "body_ReCt") >= 0)
   {
      ObjectSetInteger(0, "body_ReCt", OBJPROP_XDISTANCE, g_panel_x + (g_x_distance * 4));
      ObjectSetInteger(0, "body_ReCt", OBJPROP_YDISTANCE, g_panel_y + (g_y_distance * 4));
   }
   if(ObjectFind(0, "Sma_MAbTn") >= 0)
   {
      ObjectSetInteger(0, "Sma_MAbTn", OBJPROP_XDISTANCE, g_panel_x);
      ObjectSetInteger(0, "Sma_MAbTn", OBJPROP_YDISTANCE, g_panel_y);
   }
   if(ObjectFind(0, "Smadata_MAbTn") >= 0)
   {
      ObjectSetInteger(0, "Smadata_MAbTn", OBJPROP_XDISTANCE, g_panel_x);
      ObjectSetInteger(0, "Smadata_MAbTn", OBJPROP_YDISTANCE, g_panel_y - (g_y_distance * 34));
   }
}

// Clean up sub objects
void CleanupSubObjects()
{
   string objects_to_delete[] = {"Sma_MAbTn", "Smadata_MAbTn", "body_ReCt"};
   for(int i = 0; i < ArraySize(objects_to_delete); i++)
   {
      if(ObjectFind(0, objects_to_delete[i]) >= 0)
         ObjectDelete(0, objects_to_delete[i]);
   }
}

// Clean up all objects
void CleanupAllObjects()
{
   string objects_to_delete[] = {"panelma_MAbTn", "Sma_MAbTn", "Smadata_MAbTn", "body_ReCt"};
   for(int i = 0; i < ArraySize(objects_to_delete); i++)
   {
      if(ObjectFind(0, objects_to_delete[i]) >= 0)
         ObjectDelete(0, objects_to_delete[i]);
   }
}

// Clean up UI
void CleanupUI()
{
   CleanupAllObjects();
}

//+------------------------------------------------------------------+
//| UI Helper Functions                                             |
//+------------------------------------------------------------------+

// Create rectangle
void CreateRect(string name, int x, int y, int width, int height)
{
   if(ObjectFind(0, name) >= 0)
      ObjectDelete(0, name);
      
   ObjectCreate(0, name, OBJ_RECTANGLE_LABEL, 0, 0, 0);
   ObjectSetInteger(0, name, OBJPROP_BACK, false);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_SELECTED, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   ObjectSetInteger(0, name, OBJPROP_ZORDER, 0);
   
   // MT5標準のCORNER定数を使用
   ENUM_BASE_CORNER corner = CORNER_LEFT_UPPER;
   switch(g_display_position)
   {
      case 0: corner = CORNER_LEFT_UPPER; break;
      case 1: corner = CORNER_RIGHT_UPPER; break;
      case 2: corner = CORNER_LEFT_LOWER; break;
      case 3: corner = CORNER_RIGHT_LOWER; break;
   }
   ObjectSetInteger(0, name, OBJPROP_CORNER, corner);
   
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, name, OBJPROP_XSIZE, width);
   ObjectSetInteger(0, name, OBJPROP_YSIZE, height);
   ObjectSetInteger(0, name, OBJPROP_BGCOLOR, clrWhite);
   ObjectSetInteger(0, name, OBJPROP_BORDER_COLOR, C'200,200,200');
   ObjectSetInteger(0, name, OBJPROP_BORDER_TYPE, BORDER_SUNKEN);
   ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES, g_visible_time);
}

// Create button
void CreateButton(string name, string text, int x, int y, int width, int height)
{
   if(ObjectFind(0, name) >= 0)
      ObjectDelete(0, name);
      
   ObjectCreate(0, name, OBJ_BUTTON, 0, 0, 0);
   ObjectSetString(0, name, OBJPROP_TEXT, text);
   ObjectSetString(0, name, OBJPROP_FONT, "Segoe UI");
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE, InpFontSize);
   ObjectSetInteger(0, name, OBJPROP_COLOR, C'80,80,80');
   ObjectSetInteger(0, name, OBJPROP_BACK, false);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_SELECTED, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   ObjectSetInteger(0, name, OBJPROP_ZORDER, 0);
   
   // MT5標準のCORNER定数を使用
   ENUM_BASE_CORNER corner = CORNER_LEFT_UPPER;
   switch(g_display_position)
   {
      case 0: corner = CORNER_LEFT_UPPER; break;
      case 1: corner = CORNER_RIGHT_UPPER; break;
      case 2: corner = CORNER_LEFT_LOWER; break;
      case 3: corner = CORNER_RIGHT_LOWER; break;
   }
   ObjectSetInteger(0, name, OBJPROP_CORNER, corner);
   
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, name, OBJPROP_XSIZE, width);
   ObjectSetInteger(0, name, OBJPROP_YSIZE, height);
   ObjectSetInteger(0, name, OBJPROP_BGCOLOR, C'248,248,248');
   ObjectSetInteger(0, name, OBJPROP_BORDER_COLOR, C'169,169,169');
   ObjectSetInteger(0, name, OBJPROP_TIMEFRAMES, g_visible_time);
}