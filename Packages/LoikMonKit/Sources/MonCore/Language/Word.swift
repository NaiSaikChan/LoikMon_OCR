import Foundation

/// The words on the screen. Their texts are in `Resources/words.json`, in English, Burmese and Mon. A test checks that
/// both lists agree.
public enum Word: String, CaseIterable, Sendable {
    case about, aboutTime, actualSize, addExplained, addPageNumbers, addPicture, addPictureHint, againAsk
    case againButton, againGo, againTurn, againWhy, allChecked, allCheckedState, allPages, already, asText, author
    case back, badLong, badMissing, badRepeats, blankPage, blockBad, blockEmpty, blockFailed, blockLoading
    case blockMemory, blockReading, blockReplaced, blockWaiting, bold, bookLanguage, bookTitle, burmese, busy
    case canStart, cancel, checkExplained, choose, clearAsk, clearBlocks, clearWhy, cleared, close, copied, copyText
    case cover, coverChange, coverFirst, coverNone, coverOwn, coverPick, coverType, credits, cutMargins
    case cutMarginsHint, degrees, delete, deleteAsk, deleteWhy, diskProblem, documentName, documents, drawBlock
    case drawHint, dropFiles, dropNow, earlier, english, epubHint, exportAll, exportButton, exportChecked
    case exportExplained, exportThis, exportTitle, exported, failedDamagedModel, failedMark, failedMemory
    case failedNoModel, failedOther, failedPage, fileDamaged, filePassword, fileProblem, fileType, find, findButton
    case findHint, findTitle, fitWidth, font, fontNoMon, fontNotInside, fontsOfApp, fontsOfMac, fontsOther, format
    case found, foundNone, freeHint, general, goOn, heading, help, hero, home, hours, italic, joinPrevious, keyJoin
    case keyPage, keySplit, keyStyle, kinds, language, largerText, later, loading, lookingForPictures, making
    case markDone, markHint, minutes, modelAutomatic, modelBack, modelBackWhy, modelDamaged, modelDiskFull
    case modelDownload, modelDownloading, modelInstalled, modelLook, modelLooking, modelNeeded, modelNeededWhy
    case modelNeedsApp, modelNewest, modelNone, modelOffline, modelPreparing, modelServer, modelTitle, modelUpdate
    case modelUpdateButton, modelUpdateWhy, mon, moreFiles, morePage, moveDown, moveUp, needsLook, newPages, next
    case nextPage, noDocuments, noText, notReadYet, `open`, optional, original, page, pageList, pageNumbers, pages
    case pagesExplained, paragraph, pause, pausedLine, pausing, pdfHint, pickHint, picture, pictureRemoved, pictures
    case picturesMissing, placing, plainText, previousPage, privacy, rangeBad, rangeHint, rangeNone, readMark
    case readPicture, readingLine, redo, removeBlock, removeBlockHint, removeFile, removeFileAsk, removeFileWhy
    case removeParagraph, removed, rename, replaceAll, replaceWith, replaced, replacedNone, restore, restoreAsk
    case restoreGo, restoreWhy, reveal, save, saved, saving, selectDocument, settings, setupTitle, shortcuts
    case showBlocks, skipPictures, smallerText, somePages, start, stateCheck, stateFailed, stateNew, statePaused
    case stateReading, stateWaiting, stepAdd, stepCheck, stepExport, stepPages, textHint, textOnly, textPanel
    case textSize, themeColor, themeOwn, themeUsual, timeLeft, toEditor, toRead, tryAgain, turn, typeHere
    case underOneMinute, undo, undoIt, unknown, unmark, unsaved, version, waitingAgain, waitingDraw, waitingLine
    case waitingPage, warnCheck, warnWaiting, welcomeExplained, whichPages, withPictures, wordHint, year, yearHint
    case yearWrong, zoomIn, zoomOut
}
