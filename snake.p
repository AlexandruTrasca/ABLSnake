/*------------------------------------------------------------------------
    File        : snake.p
    Purpose     : Snake, drawn with classic ABL GUI widgets only
                  (one window, one frame, dynamic RECTANGLE widgets).

    Run         : prowin -p snake.p

    Keys        : arrow keys  steer
                  P           pause / resume
                  ESC         quit

    How it works
      - The board is a grid of COLS x ROWS cells, each CELL pixels.
      - Every snake segment is one RECTANGLE widget. A move does not
        redraw the snake: the tail rectangle is moved to the new head
        cell, so each tick touches one or two widgets.
      - There is no timer in classic ABL, so the game loop is
        WAIT-FOR ... PAUSE <seconds left until the next tick>, with
        ETIME as the clock. A key press applies U1 to the window,
        which ends the WAIT-FOR early; the loop then waits for the
        rest of the tick.
  ----------------------------------------------------------------------*/

&SCOPED-DEFINE COLS       30
&SCOPED-DEFINE ROWS       20
&SCOPED-DEFINE CELL       16
&SCOPED-DEFINE BOARD-W    480
&SCOPED-DEFINE BOARD-H    320
&SCOPED-DEFINE MAX-LENGTH 600

/* colour table entries of the default session colour table */
&SCOPED-DEFINE COLOR-BOARD 0
&SCOPED-DEFINE COLOR-BODY  2
&SCOPED-DEFINE COLOR-HEAD  10
&SCOPED-DEFINE COLOR-FOOD  12

&SCOPED-DEFINE START-SPEED 150
&SCOPED-DEFINE MIN-SPEED   60

DEFINE VARIABLE hGameWindow     AS HANDLE NO-UNDO.
DEFINE VARIABLE hPreviousWindow AS HANDLE NO-UNDO.
DEFINE VARIABLE hFood       AS HANDLE  NO-UNDO.

/* the snake is a ring buffer: iHead is the head's slot, iLength the size */
DEFINE VARIABLE hSegment    AS HANDLE  NO-UNDO EXTENT {&MAX-LENGTH}.
DEFINE VARIABLE iSegmentX   AS INTEGER NO-UNDO EXTENT {&MAX-LENGTH}.
DEFINE VARIABLE iSegmentY   AS INTEGER NO-UNDO EXTENT {&MAX-LENGTH}.
DEFINE VARIABLE iHead       AS INTEGER NO-UNDO.
DEFINE VARIABLE iLength     AS INTEGER NO-UNDO.

/* one flag per board cell: TRUE when the snake is on it */
DEFINE VARIABLE lOccupied   AS LOGICAL NO-UNDO EXTENT {&MAX-LENGTH}.

DEFINE VARIABLE iFoodX      AS INTEGER NO-UNDO.
DEFINE VARIABLE iFoodY      AS INTEGER NO-UNDO.
DEFINE VARIABLE iDirX       AS INTEGER NO-UNDO.
DEFINE VARIABLE iDirY       AS INTEGER NO-UNDO.
DEFINE VARIABLE iNextDirX   AS INTEGER NO-UNDO.
DEFINE VARIABLE iNextDirY   AS INTEGER NO-UNDO.
DEFINE VARIABLE iScore      AS INTEGER NO-UNDO.
DEFINE VARIABLE iSpeed      AS INTEGER NO-UNDO.
DEFINE VARIABLE iNextTick   AS INT64   NO-UNDO.
DEFINE VARIABLE iWait       AS INT64   NO-UNDO.
DEFINE VARIABLE lPaused     AS LOGICAL NO-UNDO.
DEFINE VARIABLE lGameOver   AS LOGICAL NO-UNDO.
DEFINE VARIABLE lQuit       AS LOGICAL NO-UNDO.
DEFINE VARIABLE lPlayAgain  AS LOGICAL NO-UNDO.
DEFINE VARIABLE cEndReason  AS CHARACTER NO-UNDO.

FUNCTION CellOf     RETURNS INTEGER (piX AS INTEGER, piY AS INTEGER) FORWARD.
FUNCTION SlotOfTail RETURNS INTEGER () FORWARD.

DEFINE FRAME fBoard
    WITH NO-BOX NO-LABELS THREE-D OVERLAY
         AT X 0 Y 0 SIZE-PIXELS {&BOARD-W} BY {&BOARD-H}
         BGCOLOR {&COLOR-BOARD}.

/* ---------------------------------------------------------------- */
/* window                                                           */
/* ---------------------------------------------------------------- */

CREATE WINDOW hGameWindow
    ASSIGN TITLE              = "Snake"
           WIDTH-PIXELS       = {&BOARD-W}
           HEIGHT-PIXELS      = {&BOARD-H}
           MAX-WIDTH-PIXELS   = {&BOARD-W}
           MAX-HEIGHT-PIXELS  = {&BOARD-H}
           VIRTUAL-WIDTH-PIXELS  = {&BOARD-W}
           VIRTUAL-HEIGHT-PIXELS = {&BOARD-H}
           RESIZE             = FALSE
           SCROLL-BARS        = FALSE
           STATUS-AREA        = FALSE
           MESSAGE-AREA       = FALSE
           SENSITIVE          = TRUE.

ASSIGN hPreviousWindow               = CURRENT-WINDOW
       CURRENT-WINDOW                = hGameWindow
       THIS-PROCEDURE:CURRENT-WINDOW = hGameWindow.

/* ---------------------------------------------------------------- */
/* keys                                                             */
/* ---------------------------------------------------------------- */

ON CURSOR-UP ANYWHERE DO:
    RUN SteerTo (0, -1).
    RETURN NO-APPLY.
END.

ON CURSOR-DOWN ANYWHERE DO:
    RUN SteerTo (0, 1).
    RETURN NO-APPLY.
END.

ON CURSOR-LEFT ANYWHERE DO:
    RUN SteerTo (-1, 0).
    RETURN NO-APPLY.
END.

ON CURSOR-RIGHT ANYWHERE DO:
    RUN SteerTo (1, 0).
    RETURN NO-APPLY.
END.

ON "p", "P" ANYWHERE DO:
    lPaused = NOT lPaused.
    RUN ShowScore.
    APPLY "U1" TO hGameWindow.
    RETURN NO-APPLY.
END.

ON END-ERROR ANYWHERE DO:
    lQuit = TRUE.
    APPLY "U1" TO hGameWindow.
    RETURN NO-APPLY.
END.

ON WINDOW-CLOSE OF hGameWindow DO:
    lQuit = TRUE.
    APPLY "U1" TO hGameWindow.
    RETURN NO-APPLY.
END.

/* ---------------------------------------------------------------- */
/* main loop                                                        */
/* ---------------------------------------------------------------- */

MAIN-BLOCK:
DO ON ERROR UNDO, LEAVE:
    VIEW FRAME fBoard IN WINDOW hGameWindow.
    VIEW hGameWindow.

    RUN NewGame.

    DO WHILE NOT lQuit:
        IF lGameOver THEN DO:
            lPlayAgain = TRUE.
            MESSAGE cEndReason SKIP(1)
                    "Score:" iScore SKIP(1)
                    "Play again?"
                VIEW-AS ALERT-BOX QUESTION BUTTONS YES-NO
                TITLE "Snake"
                UPDATE lPlayAgain.
            IF lPlayAgain THEN
                RUN NewGame.
            ELSE
                lQuit = TRUE.
            NEXT.
        END.

        iWait = iNextTick - ETIME.
        IF iWait <= 0 THEN DO:
            IF NOT lPaused THEN
                RUN MoveSnake.
            iNextTick = ETIME + iSpeed.
            NEXT.
        END.

        WAIT-FOR "U1" OF hGameWindow PAUSE iWait / 1000.
    END.
END.

/* no QUIT: run from an editor, the session stays open; run with
   prowin -p, the session ends when this procedure ends */
RUN ClearBoard.
CURRENT-WINDOW = hPreviousWindow.
DELETE OBJECT hGameWindow NO-ERROR.

/* ---------------------------------------------------------------- */
/* procedures                                                       */
/* ---------------------------------------------------------------- */

PROCEDURE NewGame:
    DEFINE VARIABLE iStart AS INTEGER NO-UNDO.

    RUN ClearBoard.

    ASSIGN iLength   = 0
           iHead     = 0
           iScore    = 0
           iSpeed    = {&START-SPEED}
           iDirX     = 1
           iDirY     = 0
           iNextDirX = 1
           iNextDirY = 0
           lPaused   = FALSE
           lGameOver = FALSE
           lOccupied = FALSE.

    /* three segments in the middle of the board, heading right */
    DO iStart = 1 TO 3:
        RUN AddHead (INTEGER({&COLS} / 2) - 3 + iStart,
                     INTEGER({&ROWS} / 2),
                     ?).
    END.

    CREATE RECTANGLE hFood
        ASSIGN FRAME         = FRAME fBoard:HANDLE
               WIDTH-PIXELS  = {&CELL} - 4
               HEIGHT-PIXELS = {&CELL} - 4
               EDGE-PIXELS   = 0
               FILLED        = TRUE
               BGCOLOR       = {&COLOR-FOOD}
               FGCOLOR       = {&COLOR-FOOD}.
    RUN PlaceFood.

    RUN ShowScore.
    iNextTick = ETIME + iSpeed.
END PROCEDURE.

PROCEDURE ClearBoard:
    DEFINE VARIABLE iSlot AS INTEGER NO-UNDO.

    DO iSlot = 1 TO {&MAX-LENGTH}:
        IF VALID-HANDLE(hSegment[iSlot]) THEN
            DELETE OBJECT hSegment[iSlot] NO-ERROR.
        hSegment[iSlot] = ?.
    END.
    IF VALID-HANDLE(hFood) THEN
        DELETE OBJECT hFood NO-ERROR.
    hFood = ?.
END PROCEDURE.

PROCEDURE SteerTo:
    DEFINE INPUT PARAMETER piDirX AS INTEGER NO-UNDO.
    DEFINE INPUT PARAMETER piDirY AS INTEGER NO-UNDO.

    /* no turning back onto yourself */
    IF piDirX = - iDirX AND piDirY = - iDirY THEN
        RETURN.
    ASSIGN iNextDirX = piDirX
           iNextDirY = piDirY.
    APPLY "U1" TO hGameWindow.
END PROCEDURE.

PROCEDURE MoveSnake:
    DEFINE VARIABLE iNewX  AS INTEGER NO-UNDO.
    DEFINE VARIABLE iNewY  AS INTEGER NO-UNDO.
    DEFINE VARIABLE iTail  AS INTEGER NO-UNDO.
    DEFINE VARIABLE lEats  AS LOGICAL NO-UNDO.
    DEFINE VARIABLE hReuse AS HANDLE  NO-UNDO.

    ASSIGN iDirX = iNextDirX
           iDirY = iNextDirY
           iNewX = iSegmentX[iHead] + iDirX
           iNewY = iSegmentY[iHead] + iDirY.

    IF iNewX < 1 OR iNewX > {&COLS} OR iNewY < 1 OR iNewY > {&ROWS} THEN DO:
        ASSIGN lGameOver  = TRUE
               cEndReason = "You hit the wall.".
        RETURN.
    END.

    lEats = (iNewX = iFoodX AND iNewY = iFoodY).

    /* the tail leaves its cell first, so following your own tail is allowed */
    IF NOT lEats THEN DO:
        iTail = SlotOfTail().
        ASSIGN lOccupied[CellOf(iSegmentX[iTail], iSegmentY[iTail])] = FALSE
               hReuse          = hSegment[iTail]
               hSegment[iTail] = ?
               iLength         = iLength - 1.
    END.

    IF lOccupied[CellOf(iNewX, iNewY)] THEN DO:
        ASSIGN lGameOver  = TRUE
               cEndReason = "You bit yourself.".
        RETURN.
    END.

    RUN AddHead (iNewX, iNewY, hReuse).

    IF lEats THEN DO:
        ASSIGN iScore = iScore + 1
               iSpeed = MAXIMUM({&MIN-SPEED}, iSpeed - 4).
        IF iLength >= {&MAX-LENGTH} THEN DO:
            ASSIGN lGameOver  = TRUE
                   cEndReason = "You filled the board. You win!".
            RETURN.
        END.
        RUN PlaceFood.
        RUN ShowScore.
    END.
END PROCEDURE.

/* puts a segment at (piX, piY) as the new head; phReuse is the old tail's
   rectangle when the snake only moves, ? when it grows */
PROCEDURE AddHead:
    DEFINE INPUT PARAMETER piX     AS INTEGER NO-UNDO.
    DEFINE INPUT PARAMETER piY     AS INTEGER NO-UNDO.
    DEFINE INPUT PARAMETER phReuse AS HANDLE  NO-UNDO.

    DEFINE VARIABLE hNewHead AS HANDLE NO-UNDO.

    IF iHead > 0 AND VALID-HANDLE(hSegment[iHead]) THEN
        ASSIGN hSegment[iHead]:BGCOLOR = {&COLOR-BODY}
               hSegment[iHead]:FGCOLOR = {&COLOR-BODY}.

    hNewHead = phReuse.
    IF NOT VALID-HANDLE(hNewHead) THEN
        CREATE RECTANGLE hNewHead
            ASSIGN FRAME         = FRAME fBoard:HANDLE
                   WIDTH-PIXELS  = {&CELL} - 2
                   HEIGHT-PIXELS = {&CELL} - 2
                   EDGE-PIXELS   = 0
                   FILLED        = TRUE.

    ASSIGN iHead              = iHead MOD {&MAX-LENGTH} + 1
           iLength            = iLength + 1
           iSegmentX[iHead]   = piX
           iSegmentY[iHead]   = piY
           hSegment[iHead]    = hNewHead
           lOccupied[CellOf(piX, piY)] = TRUE
           hNewHead:X         = (piX - 1) * {&CELL} + 1
           hNewHead:Y         = (piY - 1) * {&CELL} + 1
           hNewHead:BGCOLOR   = {&COLOR-HEAD}
           hNewHead:FGCOLOR   = {&COLOR-HEAD}
           hNewHead:VISIBLE   = TRUE.
END PROCEDURE.

PROCEDURE PlaceFood:
    REPEAT:
        ASSIGN iFoodX = RANDOM(1, {&COLS})
               iFoodY = RANDOM(1, {&ROWS}).
        IF NOT lOccupied[CellOf(iFoodX, iFoodY)] THEN
            LEAVE.
    END.
    ASSIGN hFood:X       = (iFoodX - 1) * {&CELL} + 2
           hFood:Y       = (iFoodY - 1) * {&CELL} + 2
           hFood:VISIBLE = TRUE.
END PROCEDURE.

PROCEDURE ShowScore:
    hGameWindow:TITLE = SUBSTITUTE("Snake - score &1&2",
                                   iScore,
                                   (IF lPaused THEN "  (paused, P to resume)" ELSE "")).
END PROCEDURE.

/* ---------------------------------------------------------------- */
/* functions                                                        */
/* ---------------------------------------------------------------- */

FUNCTION CellOf RETURNS INTEGER (piX AS INTEGER, piY AS INTEGER):
    RETURN (piY - 1) * {&COLS} + piX.
END FUNCTION.

FUNCTION SlotOfTail RETURNS INTEGER ():
    DEFINE VARIABLE iSlot AS INTEGER NO-UNDO.

    iSlot = iHead - iLength + 1.
    IF iSlot < 1 THEN
        iSlot = iSlot + {&MAX-LENGTH}.
    RETURN iSlot.
END FUNCTION.
