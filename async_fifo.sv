module async_fifo #(
    parameter int DATA_WIDTH = 8,
    parameter int FIFO_DEPTH = 8
)(
    // WRITE DOMAIN
    input  logic                 i_wr_clk,
    input  logic                 i_rst,
    input  logic                 i_wr_en,
    input  logic [DATA_WIDTH-1:0] i_data,
    output logic                 o_full,

    // READ DOMAIN
    input  logic                 i_rd_clk,
    input  logic                 i_rd_en,
    output logic [DATA_WIDTH-1:0] o_data,
    output logic                 o_empty
);

// -------------------------------------------------
// Parameters
// -------------------------------------------------
localparam int PNTR_WIDTH = $clog2(FIFO_DEPTH);

// -------------------------------------------------
// Memory
// -------------------------------------------------
logic [DATA_WIDTH-1:0] fifo [0:FIFO_DEPTH-1];

// -------------------------------------------------
// Pointers (Binary & Gray)
// -------------------------------------------------
logic [PNTR_WIDTH:0] wr_ptr_bin, rd_ptr_bin;
logic [PNTR_WIDTH:0] wr_ptr_gray, rd_ptr_gray;

logic [PNTR_WIDTH:0] wr_ptr_bin_next, wr_ptr_gray_next;

// Address extraction
logic [PNTR_WIDTH-1:0] wr_addr, rd_addr;
assign wr_addr = wr_ptr_bin[PNTR_WIDTH-1:0];
assign rd_addr = rd_ptr_bin[PNTR_WIDTH-1:0];

// -------------------------------------------------
// WRITE DOMAIN LOGIC
// -------------------------------------------------
always_ff @(posedge i_wr_clk) begin
    if (i_rst)
        wr_ptr_bin <= '0;
    else if (i_wr_en && !o_full) begin
        fifo[wr_addr] <= i_data;
        wr_ptr_bin <= wr_ptr_bin + 1;
    end
end

// Binary -> Gray
assign wr_ptr_gray = (wr_ptr_bin >> 1) ^ wr_ptr_bin;

// Next pointer (for FULL detection)
assign wr_ptr_bin_next  = wr_ptr_bin + 1;
assign wr_ptr_gray_next = (wr_ptr_bin_next >> 1) ^ wr_ptr_bin_next;

// -------------------------------------------------
// READ DOMAIN LOGIC
// -------------------------------------------------
always_ff @(posedge i_rd_clk) begin
    if (i_rst) begin
        rd_ptr_bin <= '0;
        o_data     <= '0;
    end
    else if (i_rd_en && !o_empty) begin
        o_data <= fifo[rd_addr];
        rd_ptr_bin <= rd_ptr_bin + 1;
    end
end

// Binary → Gray
assign rd_ptr_gray = (rd_ptr_bin >> 1) ^ rd_ptr_bin;

// -------------------------------------------------
// SYNCHRONIZERS
// -------------------------------------------------

// Write pointer-> Read domain
logic [PNTR_WIDTH:0] wr_ptr_gray_d, wr_ptr_gray_sync;

always_ff @(posedge i_rd_clk) begin
    if (i_rst) begin
        wr_ptr_gray_d    <= '0;
        wr_ptr_gray_sync <= '0;
    end else begin
        wr_ptr_gray_d    <= wr_ptr_gray;
        wr_ptr_gray_sync <= wr_ptr_gray_d;
    end
end

// Read pointer -> Write domain
logic [PNTR_WIDTH:0] rd_ptr_gray_d, rd_ptr_gray_sync;

always_ff @(posedge i_wr_clk) begin
    if (i_rst) begin
        rd_ptr_gray_d    <= '0;
        rd_ptr_gray_sync <= '0;
    end else begin
        rd_ptr_gray_d    <= rd_ptr_gray;
        rd_ptr_gray_sync <= rd_ptr_gray_d;
    end
end

// -------------------------------------------------
// FLAG LOGIC
// -------------------------------------------------

// EMPTY (read domain)
assign o_empty = (rd_ptr_gray == wr_ptr_gray_sync);

// FULL (write domain)
assign o_full =
    (wr_ptr_gray_next ==
     {~rd_ptr_gray_sync[PNTR_WIDTH],
      ~rd_ptr_gray_sync[PNTR_WIDTH-1],
       rd_ptr_gray_sync[PNTR_WIDTH-2:0]});

endmodule



